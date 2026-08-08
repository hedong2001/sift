import Foundation

enum MediaKind: String, Codable, Hashable, Sendable {
    case photo
    case video
    case livePhoto
}

struct MediaAsset: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let kind: MediaKind
    let creationDate: Date?
    let pixelWidth: Int
    let pixelHeight: Int
    let duration: TimeInterval

    var isVideo: Bool { kind == .video }
    var formattedDate: String {
        guard let creationDate else { return "未知日期" }
        return creationDate.formatted(date: .abbreviated, time: .omitted)
    }

    var formattedDuration: String {
        let totalSeconds = max(0, Int(duration.rounded(.down)))
        return String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60)
    }
}

enum LibraryAuthorization: Equatable, Sendable {
    case notDetermined, authorized, limited, denied, restricted

    var canRead: Bool { self == .authorized || self == .limited }
}

struct SessionSnapshot: Codable, Equatable, Sendable {
    let currentIndex: Int
    let pendingDeletionIDs: Set<String>
}

struct ReviewSession: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let createdAt: Date
    var assetIDs: [String]
    var currentIndex: Int
    var pendingDeletionIDs: Set<String>
    var history: [SessionSnapshot]
    var muted: Bool

    init(id: UUID = UUID(), assetIDs: [String], muted: Bool = true) {
        self.id = id
        self.createdAt = .now
        self.assetIDs = assetIDs
        self.currentIndex = 0
        self.pendingDeletionIDs = []
        self.history = []
        self.muted = muted
    }

    var currentAssetID: String? { assetIDs.indices.contains(currentIndex) ? assetIDs[currentIndex] : nil }
    var isFinished: Bool { currentIndex >= assetIDs.count }
}

enum SessionReducer {
    static func advance(_ session: inout ReviewSession) {
        guard !session.isFinished else { return }
        snapshot(&session)
        session.currentIndex += 1
    }

    static func markForDeletion(_ session: inout ReviewSession) {
        guard let id = session.currentAssetID else { return }
        snapshot(&session)
        session.pendingDeletionIDs.insert(id)
        session.currentIndex += 1
    }

    static func removeFromDeletion(_ id: String, session: inout ReviewSession) {
        session.pendingDeletionIDs.remove(id)
    }

    static func undo(_ session: inout ReviewSession) {
        guard let prior = session.history.popLast() else { return }
        session.currentIndex = prior.currentIndex
        session.pendingDeletionIDs = prior.pendingDeletionIDs
    }

    private static func snapshot(_ session: inout ReviewSession) {
        session.history.append(.init(currentIndex: session.currentIndex, pendingDeletionIDs: session.pendingDeletionIDs))
    }
}

struct RandomSessionEngine {
    func makeSession(candidates: [MediaAsset], recentIDs: Set<String>, limit: Int, muted: Bool) -> ReviewSession? {
        let unique = Dictionary(candidates.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }).values
        guard !unique.isEmpty else { return nil }
        let unseen = unique.filter { !recentIDs.contains($0.id) }.shuffled()
        let seen = unique.filter { recentIDs.contains($0.id) }.shuffled()
        let ids = Array((unseen + seen).prefix(max(1, limit))).map(\.id)
        return ReviewSession(assetIDs: ids, muted: muted)
    }
}

struct DeletionResult: Sendable {
    let deletedIDs: Set<String>
    let missingIDs: Set<String>
}

enum PhotoCleanError: LocalizedError, Equatable {
    case emptyLibrary
    case mediaUnavailable
    case deletionCancelled
    case deletionFailed(String)

    var errorDescription: String? {
        switch self {
        case .emptyLibrary: "没有可回顾的照片或视频。"
        case .mediaUnavailable: "该媒体当前无法加载，可跳过后继续。"
        case .deletionCancelled: "已取消删除，待删除项目仍然保留。"
        case .deletionFailed(let message): "删除没有完成：\(message)"
        }
    }
}
