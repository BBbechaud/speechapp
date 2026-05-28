import AVFoundation
import Combine
import Foundation

/// Owns the OpenAI Realtime speech-to-speech session. Captures microphone audio,
/// streams PCM16 chunks over a WebSocket, plays back assistant audio, and surfaces
/// connection / speaking / transcript state to the UI.
///
/// OpenAI API docs (source of truth for all event shapes / model names / audio config):
/// https://developers.openai.com/api/docs
@MainActor
final class VoiceSessionManager: NSObject, ObservableObject {

    @Published private(set) var isConnected = false
    @Published private(set) var isUserSpeaking = false
    @Published private(set) var isAISpeaking = false
    @Published private(set) var transcript: [TranscriptMessage] = []

    // MARK: - Constants

    private static let realtimeModel = "gpt-realtime-2"
    private static let realtimeHost = "api.openai.com"
    private static let inputSampleRate: Double = 24_000
    private static let outputSampleRate: Double = 24_000
    private static let defaultVoice = "alloy"

    // MARK: - Networking

    private var urlSession: URLSession?
    private var socket: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?

    // MARK: - Audio

    private let audioEngine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var inputTapInstalled = false
    private var audioStarted = false

    private let outputFormat: AVAudioFormat = {
        AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: VoiceSessionManager.outputSampleRate,
            channels: 1,
            interleaved: false
        )!
    }()

    private let pcm16InputFormat: AVAudioFormat = {
        AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: VoiceSessionManager.inputSampleRate,
            channels: 1,
            interleaved: true
        )!
    }()

    // MARK: - Session state

    private var shouldTriggerInitialResponse = false
    private var pendingAssistantText: String = ""
    private var pendingUserTranscripts: [String: String] = [:]

    // MARK: - Public API

    /// Boots a new realtime session. Idempotent: if a session is already running it is torn down first.
    func startSession(systemPrompt: String, aiStartsConversation: Bool) async {
        await teardown()

        guard let apiKey = Self.resolvedAPIKey() else {
            print("VoiceSessionManager: missing OPENAI_API_KEY — paste it into Secrets.local.xcconfig and rebuild.")
            return
        }

        let granted = await ensureMicrophonePermission()
        guard granted else {
            print("VoiceSessionManager: microphone permission not granted.")
            return
        }

        shouldTriggerInitialResponse = aiStartsConversation
        transcript = []
        pendingAssistantText = ""
        pendingUserTranscripts = [:]

        do {
            try configureAudioSession()
            try startAudio()
        } catch {
            print("VoiceSessionManager: failed to start audio engine: \(error)")
            return
        }

        connectSocket(apiKey: apiKey, systemPrompt: systemPrompt)
    }

    /// Tears the session down. Safe to call multiple times.
    func endSession() {
        Task { await teardown() }
    }

    // MARK: - WebSocket

    private func connectSocket(apiKey: String, systemPrompt: String) {
        var components = URLComponents()
        components.scheme = "wss"
        components.host = Self.realtimeHost
        components.path = "/v1/realtime"
        components.queryItems = [URLQueryItem(name: "model", value: Self.realtimeModel)]

        guard let url = components.url else {
            print("VoiceSessionManager: failed to build realtime URL.")
            return
        }

        var request = URLRequest(url: url)
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let configuration = URLSessionConfiguration.default
        configuration.waitsForConnectivity = false
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        self.urlSession = session

        let task = session.webSocketTask(with: request)
        self.socket = task
        task.resume()

        receiveTask = Task { [weak self] in
            await self?.receiveLoop()
        }

        Task { [weak self] in
            await self?.sendInitialSessionConfig(systemPrompt: systemPrompt)
        }
    }

    private func sendInitialSessionConfig(systemPrompt: String) async {
        let sessionUpdate: [String: Any] = [
            "type": "session.update",
            "session": [
                "type": "realtime",
                "model": Self.realtimeModel,
                "output_modalities": ["audio"],
                "instructions": systemPrompt,
                // Hard cap per assistant turn. Persona replies are constrained to 1-3
                // sentences (~50-100 text + ~400-700 audio output tokens). 1024 leaves
                // generous headroom for normal turns while preventing a runaway monologue
                // from quietly burning output tokens.
                "max_output_tokens": 1024,
                // Retention-ratio truncation amortizes cache busts across multiple turns
                // instead of trimming exactly to the limit each turn. Per the OpenAI
                // realtime-costs guide, this raises cache rate (more audio input lands at
                // the $0.40/1M cached rate) and bounds per-turn input cost on long
                // sessions. 8000 post-instruction tokens ≈ several minutes of dialog.
                "truncation": [
                    "type": "retention_ratio",
                    "retention_ratio": 0.8,
                    "token_limits": [
                        "post_instructions": 8000
                    ]
                ],
                "audio": [
                    "input": [
                        "format": [
                            "type": "audio/pcm",
                            "rate": Int(Self.inputSampleRate)
                        ],
                        // server_vad means OpenAI commits the input buffer only when speech
                        // is detected. Silence between turns is dropped before it counts as
                        // input tokens, so leaving the mic streaming costs ~nothing during
                        // dead air. Do not switch to manual-commit without restoring this.
                        "turn_detection": [
                            "type": "server_vad",
                            "threshold": 0.5,
                            "prefix_padding_ms": 300,
                            "silence_duration_ms": 500,
                            "create_response": true
                        ],
                        "transcription": [
                            "model": "whisper-1"
                        ]
                    ],
                    "output": [
                        "format": [
                            "type": "audio/pcm",
                            "rate": Int(Self.outputSampleRate)
                        ],
                        "voice": Self.defaultVoice
                    ]
                ]
            ]
        ]
        await sendJSON(sessionUpdate)

        if shouldTriggerInitialResponse {
            shouldTriggerInitialResponse = false
            await sendJSON(["type": "response.create"])
        }
    }

    private func receiveLoop() async {
        guard let socket else { return }
        while !Task.isCancelled {
            do {
                let message = try await socket.receive()
                switch message {
                case .data(let data):
                    handleIncomingPayload(data)
                case .string(let text):
                    if let data = text.data(using: .utf8) {
                        handleIncomingPayload(data)
                    }
                @unknown default:
                    break
                }
            } catch {
                if !Task.isCancelled {
                    print("VoiceSessionManager: receive error: \(error)")
                }
                await MainActor.run {
                    self.isConnected = false
                    self.isAISpeaking = false
                    self.isUserSpeaking = false
                }
                return
            }
        }
    }

    private func handleIncomingPayload(_ data: Data) {
        guard
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let type = json["type"] as? String
        else {
            return
        }
        handleEvent(type: type, payload: json)
    }

    private func handleEvent(type: String, payload: [String: Any]) {
        switch type {
        case "session.created", "session.updated":
            isConnected = true

        case "input_audio_buffer.speech_started":
            isUserSpeaking = true

        case "input_audio_buffer.speech_stopped":
            isUserSpeaking = false

        case "conversation.item.input_audio_transcription.delta":
            if
                let itemID = payload["item_id"] as? String,
                let delta = payload["delta"] as? String
            {
                pendingUserTranscripts[itemID, default: ""] += delta
            }

        case "conversation.item.input_audio_transcription.completed":
            let itemID = payload["item_id"] as? String
            let finalText = (payload["transcript"] as? String)
                ?? itemID.flatMap { pendingUserTranscripts[$0] }
                ?? ""
            if let itemID { pendingUserTranscripts.removeValue(forKey: itemID) }
            let trimmed = finalText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                transcript.append(TranscriptMessage(role: .user, text: trimmed))
            }

        case "response.audio.delta", "response.output_audio.delta":
            isAISpeaking = true
            if
                let base64 = payload["delta"] as? String,
                let pcmData = Data(base64Encoded: base64)
            {
                enqueueAssistantAudio(pcmData)
            }

        case "response.audio.done", "response.output_audio.done":
            isAISpeaking = false

        case "response.audio_transcript.delta", "response.output_audio_transcript.delta":
            if let delta = payload["delta"] as? String {
                pendingAssistantText += delta
            }

        case "response.audio_transcript.done", "response.output_audio_transcript.done":
            let finalText = (payload["transcript"] as? String) ?? pendingAssistantText
            pendingAssistantText = ""
            let trimmed = finalText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                transcript.append(TranscriptMessage(role: .assistant, text: trimmed))
            }

        case "response.done":
            isAISpeaking = false

        case "error":
            if
                let errorPayload = payload["error"] as? [String: Any],
                let message = errorPayload["message"] as? String
            {
                print("VoiceSessionManager: realtime error: \(message)")
            } else {
                print("VoiceSessionManager: realtime error: \(payload)")
            }

        default:
            break
        }
    }

    private func sendJSON(_ payload: [String: Any]) async {
        guard let socket else { return }
        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [])
            guard let text = String(data: data, encoding: .utf8) else { return }
            try await socket.send(.string(text))
        } catch {
            print("VoiceSessionManager: send error: \(error)")
        }
    }

    // MARK: - Microphone permission

    private func ensureMicrophonePermission() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            return true
        case .denied:
            return false
        case .undetermined:
            return await AVAudioApplication.requestRecordPermission()
        @unknown default:
            return false
        }
    }

    // MARK: - Audio engine

    private func configureAudioSession() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord,
            mode: .voiceChat,
            options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP]
        )
        try session.setActive(true, options: [])
    }

    private func startAudio() throws {
        if audioStarted { return }

        if !audioEngine.attachedNodes.contains(playerNode) {
            audioEngine.attach(playerNode)
        }

        let input = audioEngine.inputNode
        // Apple voice processing applies hardware AEC + noise suppression + AGC so the
        // persona's audio coming out of the iPhone speaker is removed from the mic feed
        // before it reaches OpenAI's VAD. Without this the model interrupts itself.
        // Must be enabled before the engine starts, and before reading inputNode formats.
        do {
            try input.setVoiceProcessingEnabled(true)
        } catch {
            print("VoiceSessionManager: voice processing unavailable, continuing without AEC: \(error)")
        }

        let mainMixer = audioEngine.mainMixerNode
        audioEngine.connect(playerNode, to: mainMixer, format: outputFormat)

        let hardwareFormat = input.outputFormat(forBus: 0)

        guard
            let converter = AVAudioConverter(from: hardwareFormat, to: pcm16InputFormat),
            hardwareFormat.sampleRate > 0
        else {
            throw NSError(
                domain: "VoiceSessionManager",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Could not build audio converter from hardware format \(hardwareFormat)."]
            )
        }

        if inputTapInstalled {
            input.removeTap(onBus: 0)
            inputTapInstalled = false
        }

        let targetFormat = pcm16InputFormat
        input.installTap(onBus: 0, bufferSize: 4_096, format: hardwareFormat) { [weak self] buffer, _ in
            Self.processCapturedBuffer(
                buffer,
                converter: converter,
                targetFormat: targetFormat,
                forwardTo: self
            )
        }
        inputTapInstalled = true

        audioEngine.prepare()
        try audioEngine.start()
        playerNode.play()
        audioStarted = true
    }

    private func stopAudio() {
        if inputTapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            inputTapInstalled = false
        }
        if playerNode.isPlaying { playerNode.stop() }
        if audioEngine.isRunning { audioEngine.stop() }
        audioStarted = false

        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }

    /// Runs on the audio I/O thread. Converts the captured buffer to PCM16 @ 24 kHz mono
    /// and hops back to the main actor to forward the bytes over the WebSocket.
    private nonisolated static func processCapturedBuffer(
        _ buffer: AVAudioPCMBuffer,
        converter: AVAudioConverter,
        targetFormat: AVAudioFormat,
        forwardTo manager: VoiceSessionManager?
    ) {
        let inputSampleRate = buffer.format.sampleRate
        guard inputSampleRate > 0 else { return }
        let ratio = targetFormat.sampleRate / inputSampleRate
        let targetFrameCapacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio + 1)
        guard
            targetFrameCapacity > 0,
            let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: targetFrameCapacity)
        else { return }

        var consumed = false
        var conversionError: NSError?
        let status = converter.convert(to: outputBuffer, error: &conversionError) { _, inputStatus in
            if consumed {
                inputStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            inputStatus.pointee = .haveData
            return buffer
        }
        if status == .error || status == .endOfStream { return }

        guard let channel = outputBuffer.int16ChannelData else { return }
        let frameLength = Int(outputBuffer.frameLength)
        guard frameLength > 0 else { return }
        let byteCount = frameLength * MemoryLayout<Int16>.size
        let pcmData = Data(bytes: channel[0], count: byteCount)
        let base64 = pcmData.base64EncodedString()

        let payload: [String: Any] = [
            "type": "input_audio_buffer.append",
            "audio": base64
        ]
        Task { [weak manager] in
            await manager?.sendJSON(payload)
        }
    }

    private func enqueueAssistantAudio(_ pcm16Data: Data) {
        guard !pcm16Data.isEmpty else { return }
        let sampleCount = pcm16Data.count / MemoryLayout<Int16>.size
        guard sampleCount > 0 else { return }

        guard
            let pcmBuffer = AVAudioPCMBuffer(
                pcmFormat: outputFormat,
                frameCapacity: AVAudioFrameCount(sampleCount)
            ),
            let floatChannel = pcmBuffer.floatChannelData
        else { return }

        pcmBuffer.frameLength = AVAudioFrameCount(sampleCount)

        let scale = Float(Int16.max)
        pcm16Data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
            let int16Pointer = raw.bindMemory(to: Int16.self)
            for index in 0..<sampleCount {
                floatChannel[0][index] = Float(int16Pointer[index]) / scale
            }
        }

        playerNode.scheduleBuffer(pcmBuffer, completionHandler: nil)
        if !playerNode.isPlaying {
            playerNode.play()
        }
    }

    // MARK: - Teardown

    private func teardown() async {
        receiveTask?.cancel()
        receiveTask = nil

        if isAISpeaking {
            await sendJSON(["type": "response.cancel"])
        }

        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil

        stopAudio()

        isConnected = false
        isAISpeaking = false
        isUserSpeaking = false
        pendingAssistantText = ""
        pendingUserTranscripts = [:]
    }

    // MARK: - Key resolution

    private static func resolvedAPIKey() -> String? {
        if let plistValue = Bundle.main.object(forInfoDictionaryKey: "OPENAI_API_KEY") as? String {
            let trimmed = plistValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty,
               !(trimmed.hasPrefix("__") && trimmed.hasSuffix("__")) {
                return trimmed
            }
        }
        if let env = ProcessInfo.processInfo.environment["OPENAI_API_KEY"] {
            let trimmed = env.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty,
               !(trimmed.hasPrefix("__") && trimmed.hasSuffix("__")) {
                return trimmed
            }
        }
        return nil
    }
}

// MARK: - URLSessionWebSocketDelegate

extension VoiceSessionManager: URLSessionWebSocketDelegate {
    nonisolated func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        Task { @MainActor in
            self.isConnected = true
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        Task { @MainActor in
            self.isConnected = false
            self.isAISpeaking = false
            self.isUserSpeaking = false
        }
    }
}

// MARK: - Transcript

struct TranscriptMessage: Equatable {
    enum Role: Equatable {
        case user
        case assistant
    }

    let role: Role
    let text: String
}
