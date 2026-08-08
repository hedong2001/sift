import XCTest
@testable import PhotoClean

final class SessionEngineTests: XCTestCase {
    private func asset(_ id: String) -> MediaAsset {
        .init(id: id, kind: .photo, creationDate: nil, pixelWidth: 100, pixelHeight: 100, duration: 0)
    }

    func testSessionDoesNotRepeatAssets() {
        let candidates = (0..<20).map { asset("asset-\($0)") }
        let session = RandomSessionEngine().makeSession(candidates: candidates, recentIDs: [], limit: 10, muted: true)
        XCTAssertEqual(session?.assetIDs.count, 10)
        XCTAssertEqual(Set(session?.assetIDs ?? []).count, 10)
    }

    func testUnseenAssetsArePreferredBeforeSeenAssets() {
        let candidates = [asset("seen"), asset("new-1"), asset("new-2")]
        let session = RandomSessionEngine().makeSession(candidates: candidates, recentIDs: ["seen"], limit: 2, muted: true)
        XCTAssertEqual(Set(session?.assetIDs ?? []), ["new-1", "new-2"])
    }

    func testMarkAndUndoRestoresQueueState() {
        var session = ReviewSession(assetIDs: ["a", "b"])
        SessionReducer.markForDeletion(&session)
        XCTAssertEqual(session.currentIndex, 1)
        XCTAssertEqual(session.pendingDeletionIDs, ["a"])
        SessionReducer.undo(&session)
        XCTAssertEqual(session.currentIndex, 0)
        XCTAssertTrue(session.pendingDeletionIDs.isEmpty)
    }

    func testAdvanceFinishesAtEndOfQueue() {
        var session = ReviewSession(assetIDs: ["a"])
        SessionReducer.advance(&session)
        XCTAssertTrue(session.isFinished)
        SessionReducer.advance(&session)
        XCTAssertEqual(session.currentIndex, 1)
    }

    func testResumeReturnsFinishedSessionToLastMedia() {
        var session = ReviewSession(assetIDs: ["a", "b"])
        SessionReducer.advance(&session)
        SessionReducer.advance(&session)

        SessionReducer.resume(&session)

        XCTAssertEqual(session.currentIndex, 1)
        XCTAssertEqual(session.currentAssetID, "b")
        XCTAssertFalse(session.isFinished)
    }

    func testBackReturnsToPreviousItemWithoutChangingDeletionChoice() {
        var session = ReviewSession(assetIDs: ["a", "b", "c"])
        SessionReducer.markForDeletion(&session)
        SessionReducer.advance(&session)

        SessionReducer.back(&session)

        XCTAssertEqual(session.currentIndex, 1)
        XCTAssertEqual(session.pendingDeletionIDs, ["a"])
        SessionReducer.back(&session)
        XCTAssertEqual(session.currentIndex, 0)
        SessionReducer.back(&session)
        XCTAssertEqual(session.currentIndex, 0)
    }

    func testLibraryMetricsSeparatePhotosAndVideos() {
        let photo = MediaAsset(id: "photo", kind: .photo, creationDate: nil, pixelWidth: 4_000, pixelHeight: 3_000, duration: 0)
        let video = MediaAsset(id: "video", kind: .video, creationDate: nil, pixelWidth: 1_920, pixelHeight: 1_080, duration: 60)
        let metrics = LibraryMetrics(assets: [photo, video])

        XCTAssertEqual(metrics.photoCount, 1)
        XCTAssertEqual(metrics.videoCount, 1)
        XCTAssertEqual(metrics.totalCount, 2)
        XCTAssertEqual(metrics.estimatedTotalBytes, photo.estimatedByteSize + video.estimatedByteSize)
    }

    func testCleanupStatsRecordOnlySuccessfulNonemptyCleanup() {
        let photo = MediaAsset(id: "photo", kind: .livePhoto, creationDate: nil, pixelWidth: 4_000, pixelHeight: 3_000, duration: 0)
        let video = MediaAsset(id: "video", kind: .video, creationDate: nil, pixelWidth: 1_920, pixelHeight: 1_080, duration: 30)
        let date = Date(timeIntervalSince1970: 100)
        var stats = CleanupStats()

        stats.record(deletedAssets: [photo, video], at: date)
        stats.record(deletedAssets: [], at: .now)

        XCTAssertEqual(stats.deletedPhotoCount, 1)
        XCTAssertEqual(stats.deletedVideoCount, 1)
        XCTAssertEqual(stats.deletedItemCount, 2)
        XCTAssertEqual(stats.cleanupSessions, 1)
        XCTAssertEqual(stats.lastCleanupDate, date)
        XCTAssertEqual(stats.estimatedBytesReclaimed, photo.estimatedByteSize + video.estimatedByteSize)
    }
}
