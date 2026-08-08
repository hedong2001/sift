import AVFoundation
import PhotosUI
import SwiftUI
import UIKit

@MainActor final class AppViewModel: ObservableObject {
    enum Route: Equatable { case onboarding, blocked, home, review, deletionReview, completion }

    @Published private(set) var route: Route = .onboarding
    @Published private(set) var authorization: LibraryAuthorization = .notDetermined
    @Published private(set) var assets: [MediaAsset] = []
    @Published private(set) var libraryMetrics = LibraryMetrics()
    @Published private(set) var cleanupStats = CleanupStats()
    @Published private(set) var reviewedCount = 0
    @Published var session: ReviewSession?
    @Published var currentImage: UIImage?
    @Published var currentPlayerItem: AVPlayerItem?
    @Published var currentLivePhoto: PHLivePhoto?
    @Published var isLoadingMedia = false
    @Published var errorMessage: String?
    @Published var completedDeletionCount = 0
    @Published var completedDeletionBytes: Int64 = 0
    @AppStorage("sessionSize") var sessionSize = 10
    @AppStorage("defaultMuted") var defaultMuted = true
    @AppStorage("hapticsEnabled") var hapticsEnabled = true

    let library = PhotoLibraryService()
    private let history = SessionStore()
    private let engine = RandomSessionEngine()
    private let lightImpactGenerator = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpactGenerator = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpactGenerator = UIImpactFeedbackGenerator(style: .heavy)
    private let selectionGenerator = UISelectionFeedbackGenerator()
    private let notificationGenerator = UINotificationFeedbackGenerator()
    private var currentLoad: Task<Void, Never>?

    init() {
        if ![5, 10, 30].contains(sessionSize) { sessionSize = 10 }
        cleanupStats = history.cleanupStats()
        library.onLibraryChanged = { [weak self] in self?.refreshLibrary() }
        refreshAuthorization()
    }

    var currentAsset: MediaAsset? {
        guard let id = session?.currentAssetID else { return nil }
        return assets.first(where: { $0.id == id })
    }
    var deletionAssets: [MediaAsset] { assets.filter { session?.pendingDeletionIDs.contains($0.id) == true } }
    var totalCount: Int { session?.assetIDs.count ?? 0 }
    var progress: Int { min((session?.currentIndex ?? 0) + 1, totalCount) }
    var canGoBack: Bool { (session?.currentIndex ?? 0) > 0 }
    var hasSavedSession: Bool { history.loadSession() != nil }
    var estimatedLibraryStorage: String { StorageText.format(libraryMetrics.estimatedTotalBytes) }
    var estimatedPhotoStorage: String { StorageText.format(libraryMetrics.estimatedPhotoBytes) }
    var estimatedVideoStorage: String { StorageText.format(libraryMetrics.estimatedVideoBytes) }
    var pendingDeletionStorage: String { StorageText.format(deletionAssets.reduce(0) { $0 + $1.estimatedByteSize }) }
    var reclaimedStorage: String { StorageText.format(cleanupStats.estimatedBytesReclaimed) }
    var reviewFraction: Double {
        guard libraryMetrics.totalCount > 0 else { return 0 }
        return min(1, Double(reviewedCount) / Double(libraryMetrics.totalCount))
    }
    var lastCleanupText: String {
        cleanupStats.lastCleanupDate?.formatted(date: .abbreviated, time: .omitted) ?? "尚未清理"
    }

    func refreshAuthorization() {
        authorization = library.authorizationStatus()
        if authorization.canRead {
            refreshLibrary()
            if route == .onboarding || route == .blocked { route = .home }
        } else {
            route = authorization == .notDetermined ? .onboarding : .blocked
        }
    }

    func requestAccess() {
        Task {
            authorization = await library.requestAuthorization()
            if authorization.canRead { refreshLibrary(); route = .home } else { route = .blocked }
        }
    }

    func refreshLibrary() {
        guard authorization.canRead else { return }
        assets = library.fetchAssets()
        libraryMetrics = LibraryMetrics(assets: assets)
        reviewedCount = Set(assets.map(\.id)).intersection(history.recentIDs()).count
        reconcileActiveSession()
    }

    func startNewSession() {
        guard let fresh = engine.makeSession(candidates: assets, recentIDs: history.recentIDs(), limit: sessionSize, muted: defaultMuted) else {
            errorMessage = PhotoCleanError.emptyLibrary.localizedDescription
            return
        }
        impactFeedback(.medium)
        session = fresh
        history.save(fresh)
        route = .review
        loadCurrentMedia()
    }

    func continueSession() {
        guard let saved = history.loadSession() else { startNewSession(); return }
        let accessible = Set(assets.map(\.id))
        var restored = saved
        restored.assetIDs.removeAll { !accessible.contains($0) }
        restored.pendingDeletionIDs.formIntersection(accessible)
        restored.currentIndex = min(restored.currentIndex, restored.assetIDs.count)
        session = restored
        route = restored.isFinished ? .deletionReview : .review
        impactFeedback(.medium)
        if route == .review { loadCurrentMedia() }
    }

    func advance() { mutateSession { SessionReducer.advance(&$0) }; selectionFeedback() }
    func goBack() {
        guard canGoBack else { return }
        mutateSession { SessionReducer.back(&$0) }
        impactFeedback(.medium)
    }
    func markForDeletion() { mutateSession { SessionReducer.markForDeletion(&$0) }; warningFeedback() }
    func undo() { mutateSession { SessionReducer.undo(&$0) }; impactFeedback(.medium) }

    func handleDrag(_ translation: CGSize) {
        let horizontal = abs(translation.width) > abs(translation.height)
        if !horizontal && translation.height < -90 && abs(translation.height) > abs(translation.width) * 1.15 { markForDeletion() }
        else if horizontal && translation.width < -80 { advance() }
        else if horizontal && translation.width > 80 { goBack() }
    }

    func finish() { route = .deletionReview; currentLoad?.cancel(); currentPlayerItem = nil; currentLivePhoto = nil }
    func resumeReview() {
        guard var restored = session, !restored.assetIDs.isEmpty else {
            endSession()
            return
        }
        SessionReducer.resume(&restored)
        session = restored
        history.save(restored)
        route = .review
        loadCurrentMedia()
    }
    func toggleMute() {
        guard var updated = session else { return }
        updated.muted.toggle()
        session = updated
        history.save(updated)
        selectionFeedback()
    }

    func removeFromDeletion(_ id: String) {
        guard var session else { return }
        SessionReducer.removeFromDeletion(id, session: &session)
        self.session = session
        history.save(session)
        selectionFeedback()
    }

    func commitDeletion() {
        guard let session, !session.pendingDeletionIDs.isEmpty else { complete(deleted: 0, reclaimedBytes: 0); return }
        let pendingAssets = Dictionary(uniqueKeysWithValues: deletionAssets.map { ($0.id, $0) })
        Task {
            do {
                let result = try await library.delete(ids: session.pendingDeletionIDs)
                let deletedAssets = result.deletedIDs.compactMap { pendingAssets[$0] }
                cleanupStats = history.recordCleanup(deletedAssets)
                let reclaimedBytes = deletedAssets.reduce(0) { $0 + $1.estimatedByteSize }
                complete(deleted: result.deletedIDs.count, reclaimedBytes: reclaimedBytes)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func dismissError() { errorMessage = nil }
    func manageLimitedPhotos() { library.presentLimitedPicker() }
    func openSettings() { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
    func resetHistory() { history.resetHistory(); reviewedCount = 0 }
    func resetCleanupStats() { history.resetCleanupStats(); cleanupStats = CleanupStats() }
    func testHaptics() { impactFeedback(.heavy) }
    func endSession() { history.clearSession(); session = nil; currentLoad?.cancel(); currentImage = nil; currentPlayerItem = nil; currentLivePhoto = nil; route = .home }

    func image(for id: String) async -> UIImage? { await library.thumbnail(for: id) }
    func fullImage(for id: String) async -> UIImage? { await library.image(for: id, targetSize: CGSize(width: 1_600, height: 2_200)) }
    func playerItem(for id: String) async -> AVPlayerItem? { await library.playerItem(for: id) }
    func livePhoto(for id: String) async -> PHLivePhoto? { await library.livePhoto(for: id, targetSize: CGSize(width: 1_500, height: 2_000)) }
    func captureMetadata(for id: String) async -> CaptureMetadata? { await library.captureMetadata(for: id) }
    func resourceMetadata(for id: String) -> AssetResourceMetadata? { library.resourceMetadata(for: id) }

    private func mutateSession(_ transform: (inout ReviewSession) -> Void) {
        guard var updated = session else { return }
        transform(&updated)
        session = updated
        history.save(updated)
        if updated.isFinished { finish() } else { loadCurrentMedia() }
    }

    private func loadCurrentMedia() {
        currentLoad?.cancel()
        currentImage = nil
        currentPlayerItem = nil
        currentLivePhoto = nil
        guard let asset = currentAsset, let session else {
            isLoadingMedia = false
            return
        }
        let upcoming = session.assetIDs.dropFirst(session.currentIndex + 1).prefix(2)
        library.startCaching(ids: Array(upcoming), targetSize: CGSize(width: 1_200, height: 1_600))
        isLoadingMedia = true
        currentLoad = Task { [weak self] in
            guard let self else { return }
            if asset.isVideo {
                let playerItem = await self.library.playerItem(for: asset.id)
                guard !Task.isCancelled, self.currentAsset?.id == asset.id else { return }
                self.currentPlayerItem = playerItem
            } else if asset.isLivePhoto {
                let livePhoto = await self.library.livePhoto(for: asset.id, targetSize: CGSize(width: 1_500, height: 2_000))
                guard !Task.isCancelled, self.currentAsset?.id == asset.id else { return }
                self.currentLivePhoto = livePhoto
            } else {
                let image = await self.library.image(for: asset.id, targetSize: CGSize(width: 1_500, height: 2_000))
                guard !Task.isCancelled, self.currentAsset?.id == asset.id else { return }
                self.currentImage = image
            }
            self.isLoadingMedia = false
        }
    }

    private func complete(deleted: Int, reclaimedBytes: Int64) {
        completedDeletionCount = deleted
        completedDeletionBytes = reclaimedBytes
        if let session { history.recordViewed(session.assetIDs) }
        history.clearSession()
        session = nil
        currentImage = nil
        currentPlayerItem = nil
        currentLivePhoto = nil
        route = .completion
        successFeedback()
    }

    private func reconcileActiveSession() {
        guard var active = session else { return }
        let accessible = Set(assets.map(\.id))
        let oldIDs = active.assetIDs
        let validBeforeCurrent = oldIDs.prefix(active.currentIndex).filter { accessible.contains($0) }.count
        let currentID = active.currentAssetID

        active.assetIDs.removeAll { !accessible.contains($0) }
        active.pendingDeletionIDs.formIntersection(accessible)
        active.history.removeAll()
        if let currentID, let restoredIndex = active.assetIDs.firstIndex(of: currentID) {
            active.currentIndex = restoredIndex
        } else {
            active.currentIndex = min(validBeforeCurrent, active.assetIDs.count)
        }
        session = active
        history.save(active)
        if active.assetIDs.isEmpty { finish() }
    }

    private func impactFeedback(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard hapticsEnabled else { return }
        let generator: UIImpactFeedbackGenerator
        switch style {
        case .light: generator = lightImpactGenerator
        case .medium: generator = mediumImpactGenerator
        case .heavy: generator = heavyImpactGenerator
        default: generator = mediumImpactGenerator
        }
        generator.prepare()
        generator.impactOccurred()
        generator.prepare()
    }

    private func selectionFeedback() {
        guard hapticsEnabled else { return }
        selectionGenerator.prepare()
        selectionGenerator.selectionChanged()
        selectionGenerator.prepare()
    }

    private func warningFeedback() {
        guard hapticsEnabled else { return }
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.warning)
        notificationGenerator.prepare()
    }

    private func successFeedback() {
        guard hapticsEnabled else { return }
        notificationGenerator.prepare()
        notificationGenerator.notificationOccurred(.success)
        notificationGenerator.prepare()
    }
}
