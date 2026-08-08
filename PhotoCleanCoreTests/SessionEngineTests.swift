import XCTest
@testable import PhotoCleanCore

final class SessionEngineTests: XCTestCase {
    private func asset(_ id: String) -> MediaAsset {
        MediaAsset(id: id, kind: .photo, creationDate: nil, pixelWidth: 100, pixelHeight: 100, duration: 0)
    }

    func testRandomSessionHasNoDuplicates() {
        let candidates = (0..<20).map { asset("asset-\($0)") }
        let session = RandomSessionEngine().makeSession(candidates: candidates, recentIDs: [], limit: 10, muted: true)
        XCTAssertEqual(session?.assetIDs.count, 10)
        XCTAssertEqual(Set(session?.assetIDs ?? []).count, 10)
    }

    func testUnseenMediaWinsWhenItFillsSession() {
        let candidates = [asset("seen"), asset("new-1"), asset("new-2")]
        let session = RandomSessionEngine().makeSession(candidates: candidates, recentIDs: ["seen"], limit: 2, muted: true)
        XCTAssertEqual(Set(session?.assetIDs ?? []), ["new-1", "new-2"])
    }

    func testMarkForDeletionAndUndoRestorePreviousState() {
        var session = ReviewSession(assetIDs: ["a", "b"])
        SessionReducer.markForDeletion(&session)
        XCTAssertEqual(session.currentIndex, 1)
        XCTAssertEqual(session.pendingDeletionIDs, ["a"])

        SessionReducer.undo(&session)
        XCTAssertEqual(session.currentIndex, 0)
        XCTAssertTrue(session.pendingDeletionIDs.isEmpty)
    }

    func testAdvanceNeverRunsPastEnd() {
        var session = ReviewSession(assetIDs: ["a"])
        SessionReducer.advance(&session)
        SessionReducer.advance(&session)
        XCTAssertEqual(session.currentIndex, 1)
        XCTAssertTrue(session.isFinished)
    }
}
