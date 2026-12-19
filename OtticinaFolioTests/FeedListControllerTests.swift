import XCTest
@testable import OtticinaFolio

#if DEBUG
  @MainActor
  final class FeedListControllerTests: XCTestCase {
    func testShowsOnlyUnreadCategoriesAndFeedsAndSelectsTheirScopes() {
      let snapshot = FeedSnapshot(
        unreadCount: 3,
        categories: [
          .init(id: "1", title: "Unread category", unreadCount: 3),
          .init(id: "2", title: "Read category", unreadCount: 0),
        ],
        feeds: [
          .init(id: "7", title: "Unread feed", unreadCount: 3),
          .init(id: "8", title: "Read feed", unreadCount: 0),
          .init(id: "invalid", title: "Invalid ID", unreadCount: 1),
        ],
        syncedAt: .now)
      let model = ReaderModel(previewSnapshot: snapshot)
      var selected: ArticleScope?
      let controller = FeedListController(
        readerModel: model, sessionModel: nil,
        select: { selected = $0 })
      controller.loadViewIfNeeded()
      let table = controller.tableView!
      table.layoutIfNeeded()

      XCTAssertEqual(table.numberOfSections, 3)
      XCTAssertEqual(table.numberOfRows(inSection: 0), 1)
      XCTAssertEqual(table.numberOfRows(inSection: 1), 1)
      XCTAssertEqual(table.numberOfRows(inSection: 2), 1)
      controller.tableView(table, didSelectRowAt: IndexPath(row: 0, section: 0))
      XCTAssertEqual(selected, .all)
      controller.tableView(table, didSelectRowAt: IndexPath(row: 0, section: 1))
      XCTAssertEqual(selected, .category(id: 1, title: "Unread category"))
      controller.tableView(table, didSelectRowAt: IndexPath(row: 0, section: 2))
      XCTAssertEqual(selected, .feed(id: 7, title: "Unread feed"))
    }

    func testUnsyncedErrorDoesNotCreateSelectableRows() {
      let model = ReaderModel(previewSnapshot: nil, errorMessage: "Error")
      let controller = FeedListController(
        readerModel: model, sessionModel: nil, select: { _ in })
      controller.loadViewIfNeeded()
      let table = controller.tableView!
      table.layoutIfNeeded()

      XCTAssertEqual(table.numberOfSections, 2)
      XCTAssertNil(controller.tableView(table, willSelectRowAt: IndexPath(row: 0, section: 0)))
      XCTAssertNil(controller.tableView(table, willSelectRowAt: IndexPath(row: 0, section: 1)))
    }
  }
#endif
