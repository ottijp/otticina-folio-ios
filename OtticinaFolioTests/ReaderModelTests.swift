import XCTest
@testable import OtticinaFolio

#if DEBUG
  @MainActor
  final class ReaderModelTests: XCTestCase {
    func testReadChangesUpdateCountsAndCoalescePendingChanges() {
      let model = ReaderModel(previewArticles: [
        Article(
          id: 1, feedID: 1, feedTitle: "Feed", title: "Article", url: nil,
          content: "", publishedAt: nil, isRead: false, version: 3),
      ])

      model.setRead(true, ids: [1])
      XCTAssertEqual(model.snapshot?.unreadCount, 0)
      XCTAssertEqual(model.articleCache.pending.count, 1)
      XCTAssertTrue(model.articleCache.pending[0].isRead)

      model.setRead(false, ids: [1])
      XCTAssertEqual(model.snapshot?.unreadCount, 1)
      XCTAssertEqual(model.articleCache.pending.count, 1)
      XCTAssertFalse(model.articleCache.pending[0].isRead)
      XCTAssertEqual(model.articleCache.pending[0].version, 3)
    }

    func testClearRemovesArticlesAndPendingChanges() throws {
      let model = ReaderModel(previewArticles: [
        Article(
          id: 1, feedID: 1, feedTitle: "Feed", title: "Article", url: nil,
          content: "", publishedAt: nil, isRead: false, version: 0),
      ])
      model.setRead(true, ids: [1])

      try model.clear()

      XCTAssertTrue(model.articleCache.articles.isEmpty)
      XCTAssertTrue(model.articleCache.pending.isEmpty)
      XCTAssertNil(model.snapshot)
    }
  }
#endif
