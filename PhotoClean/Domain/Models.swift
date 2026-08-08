import Foundation

enum MediaKind: String, Codable, Hashable, Sendable {
    case photo
    case video
    case livePhoto
}

struct CaptureMetadata: Equatable, Sendable {
    let camera: String?
    let lens: String?
    let aperture: String?
    let shutterSpeed: String?
    let iso: String?
    let focalLength: String?

    var hasDetails: Bool {
        [camera, lens, aperture, shutterSpeed, iso, focalLength].contains { $0 != nil }
    }
}

struct AssetResourceMetadata: Equatable, Sendable {
    let originalFilename: String?
}

struct MediaAsset: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let kind: MediaKind
    let creationDate: Date?
    let pixelWidth: Int
    let pixelHeight: Int
    let duration: TimeInterval
    let modificationDate: Date?
    let addedDate: Date?
    let latitude: Double?
    let longitude: Double?
    let isFavorite: Bool
    let isHidden: Bool
    let hasAdjustments: Bool
    let mediaSubtypes: [String]
    let sourceTypeName: String?
    let originalFilename: String?
    let uniformTypeIdentifier: String?

    init(
        id: String,
        kind: MediaKind,
        creationDate: Date?,
        pixelWidth: Int,
        pixelHeight: Int,
        duration: TimeInterval,
        modificationDate: Date? = nil,
        addedDate: Date? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        isFavorite: Bool = false,
        isHidden: Bool = false,
        hasAdjustments: Bool = false,
        mediaSubtypes: [String] = [],
        sourceTypeName: String? = nil,
        originalFilename: String? = nil,
        uniformTypeIdentifier: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.creationDate = creationDate
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.duration = duration
        self.modificationDate = modificationDate
        self.addedDate = addedDate
        self.latitude = latitude
        self.longitude = longitude
        self.isFavorite = isFavorite
        self.isHidden = isHidden
        self.hasAdjustments = hasAdjustments
        self.mediaSubtypes = mediaSubtypes
        self.sourceTypeName = sourceTypeName
        self.originalFilename = originalFilename
        self.uniformTypeIdentifier = uniformTypeIdentifier
    }

    var isVideo: Bool { kind == .video }
    var isLivePhoto: Bool { kind == .livePhoto }
    var formattedDate: String {
        guard let creationDate else { return "未知日期" }
        return creationDate.formatted(date: .abbreviated, time: .omitted)
    }

    var formattedDateTime: String {
        guard let creationDate else { return "未知拍摄时间" }
        return creationDate.formatted(date: .long, time: .shortened)
    }

    var formattedModificationDate: String {
        guard let modificationDate else { return "未知修改时间" }
        return modificationDate.formatted(date: .long, time: .shortened)
    }

    var formattedAddedDate: String {
        guard let addedDate else { return "系统未提供" }
        return addedDate.formatted(date: .long, time: .shortened)
    }

    var formattedLocation: String? {
        guard let latitude, let longitude else { return nil }
        return String(format: "%.5f, %.5f", latitude, longitude)
    }

    var statusText: String {
        [
            isFavorite ? "已收藏" : nil,
            isHidden ? "已隐藏" : nil,
            hasAdjustments ? "已编辑" : nil
        ]
        .compactMap { $0 }
        .joined(separator: "、")
    }

    var mediaTypeName: String {
        switch kind {
        case .photo: "照片"
        case .video: "视频"
        case .livePhoto: "实况照片"
        }
    }

    var formattedDimensions: String {
        "\(pixelWidth) × \(pixelHeight) 像素"
    }

    var formattedDuration: String {
        let totalSeconds = max(0, Int(duration.rounded(.down)))
        return String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60)
    }

    var estimatedByteSize: Int64 {
        let pixels = Double(max(1, pixelWidth)) * Double(max(1, pixelHeight))
        if isVideo {
            let bytesPerSecond: Double
            switch pixels {
            case 6_000_000...: bytesPerSecond = 4_000_000
            case 1_500_000...: bytesPerSecond = 1_200_000
            case 700_000...: bytesPerSecond = 650_000
            default: bytesPerSecond = 350_000
            }
            return Int64(max(350_000, max(1, duration) * bytesPerSecond))
        }

        let compressionFactor = kind == .livePhoto ? 0.48 : 0.22
        return Int64(max(150_000, pixels * compressionFactor))
    }
}

struct LibraryMetrics: Equatable, Sendable {
    var photoCount = 0
    var videoCount = 0
    var estimatedPhotoBytes: Int64 = 0
    var estimatedVideoBytes: Int64 = 0

    init(assets: [MediaAsset] = []) {
        for asset in assets {
            if asset.isVideo {
                videoCount += 1
                estimatedVideoBytes += asset.estimatedByteSize
            } else {
                photoCount += 1
                estimatedPhotoBytes += asset.estimatedByteSize
            }
        }
    }

    var totalCount: Int { photoCount + videoCount }
    var estimatedTotalBytes: Int64 { estimatedPhotoBytes + estimatedVideoBytes }
}

struct CleanupStats: Codable, Equatable, Sendable {
    var deletedPhotoCount = 0
    var deletedVideoCount = 0
    var estimatedBytesReclaimed: Int64 = 0
    var cleanupSessions = 0
    var lastCleanupDate: Date?

    var deletedItemCount: Int { deletedPhotoCount + deletedVideoCount }

    mutating func record(deletedAssets: [MediaAsset], at date: Date = .now) {
        guard !deletedAssets.isEmpty else { return }
        deletedPhotoCount += deletedAssets.lazy.filter { !$0.isVideo }.count
        deletedVideoCount += deletedAssets.lazy.filter(\.isVideo).count
        estimatedBytesReclaimed += deletedAssets.reduce(0) { $0 + $1.estimatedByteSize }
        cleanupSessions += 1
        lastCleanupDate = date
    }
}

enum StorageText {
    static func format(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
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

    static func back(_ session: inout ReviewSession) {
        guard session.currentIndex > 0 else { return }
        session.currentIndex -= 1
    }

    /// Returns a completed session to its final media item so it can be reviewed again.
    static func resume(_ session: inout ReviewSession) {
        guard session.isFinished, !session.assetIDs.isEmpty else { return }
        session.currentIndex = session.assetIDs.count - 1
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
