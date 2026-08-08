@testable import PhotoCleanCore

private func asset(_ id: String) -> MediaAsset {
    MediaAsset(id: id, kind: .photo, creationDate: nil, pixelWidth: 100, pixelHeight: 100, duration: 0)
}

@main struct PhotoCleanCoreVerifier {
    static func main() {
        let engine = RandomSessionEngine()
        let candidates = (0..<20).map { asset("asset-\($0)") }
        guard let generated = engine.makeSession(candidates: candidates, recentIDs: [], limit: 10, muted: true) else {
            fatalError("Expected a random session")
        }
        precondition(generated.assetIDs.count == 10)
        precondition(Set(generated.assetIDs).count == 10)

        let preferenceSet = [asset("seen"), asset("new-1"), asset("new-2")]
        guard let unseen = engine.makeSession(candidates: preferenceSet, recentIDs: ["seen"], limit: 2, muted: true) else {
            fatalError("Expected an unseen session")
        }
        precondition(Set(unseen.assetIDs) == ["new-1", "new-2"])

        var session = ReviewSession(assetIDs: ["a", "b"])
        SessionReducer.markForDeletion(&session)
        precondition(session.currentIndex == 1 && session.pendingDeletionIDs == ["a"])
        SessionReducer.undo(&session)
        precondition(session.currentIndex == 0 && session.pendingDeletionIDs.isEmpty)

        SessionReducer.advance(&session)
        SessionReducer.advance(&session)
        precondition(session.isFinished)

        SessionReducer.back(&session)
        precondition(session.currentIndex == 1)

        let photo = MediaAsset(id: "photo", kind: .photo, creationDate: nil, pixelWidth: 4_000, pixelHeight: 3_000, duration: 0)
        let video = MediaAsset(id: "video", kind: .video, creationDate: nil, pixelWidth: 1_920, pixelHeight: 1_080, duration: 60)
        let metrics = LibraryMetrics(assets: [photo, video])
        precondition(metrics.photoCount == 1 && metrics.videoCount == 1)
        precondition(metrics.estimatedTotalBytes == photo.estimatedByteSize + video.estimatedByteSize)

        var cleanup = CleanupStats()
        cleanup.record(deletedAssets: [photo, video])
        precondition(cleanup.deletedItemCount == 2 && cleanup.cleanupSessions == 1)
        print("PhotoClean core verification passed")
    }
}
