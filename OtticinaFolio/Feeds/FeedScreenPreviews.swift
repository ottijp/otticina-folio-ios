#if DEBUG
  import UIKit

  private let feedPreviewSnapshot = FeedSnapshot(
    unreadCount: 15,
    categories: [
      .init(id: "1", title: "テクノロジー", unreadCount: 12),
      .init(id: "2", title: "デザイン", unreadCount: 3),
      .init(id: "3", title: "既読のみ", unreadCount: 0),
    ],
    feeds: [
      .init(id: "1", title: "Swift ニュース", unreadCount: 12),
      .init(id: "2", title: "デザインの記録と日々の発見を紹介するフィード", unreadCount: 3),
      .init(id: "3", title: "既読のフィード", unreadCount: 0),
    ],
    syncedAt: .now
  )

  #Preview("フィード一覧") {
    let model = ReaderModel(previewSnapshot: feedPreviewSnapshot)
    return UINavigationController(
      rootViewController: FeedScreenController(
        readerModel: model, sessionModel: nil, select: { _ in }, openSettings: {}))
  }

  #Preview("未同期") {
    let model = ReaderModel(previewSnapshot: nil)
    return UINavigationController(
      rootViewController: FeedScreenController(
        readerModel: model, sessionModel: nil, select: { _ in }, openSettings: {}))
  }

  #Preview("同期エラー") {
    let model = ReaderModel(
      previewSnapshot: feedPreviewSnapshot, errorMessage: "Unable to communicate with the server.")
    return UINavigationController(
      rootViewController: FeedScreenController(
        readerModel: model, sessionModel: nil, select: { _ in }, openSettings: {}))
  }
#endif
