import Foundation
import Observation

/// Local persistence for user-authored `CustomScenario` values.
///
/// Backed by `UserDefaults` JSON encoding. Items are kept sorted by
/// `updatedAt` descending so the most recently touched scenario appears first.
@Observable
final class CustomScenarioStore {
    private static let defaultStorageKey: String = "speechpractice.customScenarios.v1"
    private static let unreadableBackupSuffix: String = ".unreadableBackup"

    private let userDefaults: UserDefaults
    private let storageKey: String

    private(set) var scenarios: [CustomScenario] = []

    init(
        userDefaults: UserDefaults = .standard,
        storageKey: String = Self.defaultStorageKey
    ) {
        self.userDefaults = userDefaults
        self.storageKey = storageKey
        load()
    }

    func scenario(with id: UUID) -> CustomScenario? {
        scenarios.first(where: { $0.id == id })
    }

    /// Creates or updates a scenario, stamping `updatedAt` with the current date.
    @discardableResult
    func upsert(_ scenario: CustomScenario) -> CustomScenario {
        var updated = scenario
        updated.updatedAt = Date()

        if let index = scenarios.firstIndex(where: { $0.id == updated.id }) {
            scenarios[index] = updated
        } else {
            scenarios.append(updated)
        }

        sortAndPersist()
        return updated
    }

    func delete(id: UUID) {
        scenarios.removeAll(where: { $0.id == id })
        sortAndPersist()
    }

    func clearStoredScenarios() {
        scenarios = []
        userDefaults.removeObject(forKey: storageKey)
        userDefaults.removeObject(forKey: storageKey + Self.unreadableBackupSuffix)
    }

    static func clearStoredScenarios(userDefaults: UserDefaults = .standard) {
        userDefaults.removeObject(forKey: defaultStorageKey)
        userDefaults.removeObject(forKey: defaultStorageKey + unreadableBackupSuffix)
    }

    private func sortAndPersist() {
        scenarios.sort(by: { $0.updatedAt > $1.updatedAt })
        persist()
    }

    private func load() {
        guard let data = userDefaults.data(forKey: storageKey) else {
            scenarios = []
            return
        }

        do {
            let decoded = try JSONDecoder().decode([CustomScenario].self, from: data)
            scenarios = decoded.sorted(by: { $0.updatedAt > $1.updatedAt })
        } catch {
            // Local cache is corrupt; keep the raw bytes for a future recovery path.
            // We surface this loudly in debug to catch schema drift early.
            assertionFailure("Failed to decode CustomScenario cache: \(error)")
            userDefaults.set(data, forKey: storageKey + Self.unreadableBackupSuffix)
            scenarios = []
            userDefaults.removeObject(forKey: storageKey)
        }
    }

    private func persist() {
        do {
            let encoded = try JSONEncoder().encode(scenarios)
            userDefaults.set(encoded, forKey: storageKey)
        } catch {
            assertionFailure("Failed to encode CustomScenario cache: \(error)")
        }
    }
}
