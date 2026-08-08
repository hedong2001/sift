import Foundation
import SwiftData

@Model final class StoredPayload {
    @Attribute(.unique) var key: String
    var data: Data

    init(key: String, data: Data) {
        self.key = key
        self.data = data
    }
}

@MainActor final class SessionStore {
    private let context: ModelContext?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init() {
        let configuration = ModelConfiguration("PhotoClean", isStoredInMemoryOnly: false)
        context = try? ModelContext(ModelContainer(for: StoredPayload.self, configurations: configuration))
    }

    func loadSession() -> ReviewSession? { decode("active-session", as: ReviewSession.self) }

    func save(_ session: ReviewSession) {
        guard let data = try? encoder.encode(session) else { return }
        write(key: "active-session", data: data)
    }

    func clearSession() { delete(key: "active-session") }

    func recentIDs() -> Set<String> { decode("recent-ids", as: Set<String>.self) ?? [] }

    func recordViewed(_ ids: [String]) {
        var merged = recentIDs()
        merged.formUnion(ids)
        if merged.count > 5_000 { merged = Set(merged.shuffled().prefix(2_500)) }
        guard let data = try? encoder.encode(merged) else { return }
        write(key: "recent-ids", data: data)
    }

    func resetHistory() { delete(key: "recent-ids") }

    func cleanupStats() -> CleanupStats { decode("cleanup-stats", as: CleanupStats.self) ?? CleanupStats() }

    @discardableResult
    func recordCleanup(_ assets: [MediaAsset]) -> CleanupStats {
        var stats = cleanupStats()
        stats.record(deletedAssets: assets)
        guard let data = try? encoder.encode(stats) else { return stats }
        write(key: "cleanup-stats", data: data)
        return stats
    }

    func resetCleanupStats() { delete(key: "cleanup-stats") }

    private func decode<T: Decodable>(_ key: String, as type: T.Type) -> T? {
        guard let context else { return nil }
        let descriptor = FetchDescriptor<StoredPayload>(predicate: #Predicate { $0.key == key })
        guard let payload = try? context.fetch(descriptor).first else { return nil }
        return try? decoder.decode(type, from: payload.data)
    }

    private func write(key: String, data: Data) {
        guard let context else { return }
        let descriptor = FetchDescriptor<StoredPayload>(predicate: #Predicate { $0.key == key })
        if let existing = try? context.fetch(descriptor).first { existing.data = data } else { context.insert(StoredPayload(key: key, data: data)) }
        try? context.save()
    }

    private func delete(key: String) {
        guard let context else { return }
        let descriptor = FetchDescriptor<StoredPayload>(predicate: #Predicate { $0.key == key })
        if let existing = try? context.fetch(descriptor).first { context.delete(existing); try? context.save() }
    }
}
