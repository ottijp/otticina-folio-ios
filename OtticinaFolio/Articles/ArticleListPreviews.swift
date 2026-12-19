#if DEBUG
  import UIKit

  private let articlePreviewSamples = [
    Article(
      id: 1, feedID: 1, feedTitle: "Swift ニュース", title: "新しい記事が届きました（タイトル1行本文1行）",
      url: URL(string: "https://example.com/1"),
      content: "<p>記事の内容をここに表示します．</p>",
      publishedAt: "2026-12-10T08:00:00Z", isRead: false, version: 0),
    Article(
      id: 2, feedID: 2, feedTitle: "デザインの記録",
      title: "長いタイトルの記事を一覧で読みやすく表示するためのデザインについて考える（タイトル2行本文1行）",
      url: URL(string: "https://example.com/2"),
      content: "<p>タイトルが長い場合の本文の表示も確認できます．</p>",
      publishedAt: "2026-12-09T09:30:00Z", isRead: false, version: 0),
    Article(
      id: 3, feedID: 1, feedTitle: "Swift ニュース", title: "新しい記事が届きました（タイトル1行本文2行）",
      url: URL(string: "https://example.com/1"),
      content: "<p>記事の内容をここに表示します．記事の内容をここに表示します．記事の内容をここに表示します．記事の内容をここに表示します．</p>",
      publishedAt: "2026-12-10T08:00:00Z", isRead: false, version: 0),
    Article(
      id: 4, feedID: 2, feedTitle: "簡素なフィード", title: "タイトルのみ（タイトル1行本文なし）",
      url: URL(string: "https://example.com/3"), content: "",
      publishedAt: "2026-12-09T09:30:00Z", isRead: false, version: 0),
  ]

  #Preview("記事一覧") {
    let model = ReaderModel(previewArticles: articlePreviewSamples)
    let controller = ArticleListController(model: model, scope: .all, select: { _ in })
    controller.loadViewIfNeeded()
    model.setRead(true, ids: [3])
    return UINavigationController(rootViewController: controller)
  }

  #Preview("記事がない場合") {
    UINavigationController(
      rootViewController: ArticleListController(
        model: ReaderModel(previewArticles: []), scope: .all, select: { _ in }))
  }

  #Preview("同期エラー") {
    let model = ReaderModel(previewArticles: articlePreviewSamples)
    model.errorMessage = "Unable to communicate with the server."
    return UINavigationController(
      rootViewController: ArticleListController(
        model: model, scope: .all, select: { _ in }))
  }
#endif
