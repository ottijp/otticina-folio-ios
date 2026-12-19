#if DEBUG
  import UIKit

  private let detailPreviewArticle = Article(
    id: 1,
    feedID: 1,
    feedTitle: "Swift ニュース",
    title: "読みやすい記事画面を作る",
    url: URL(string: "https://example.com/article"),
    content: """
      <p>記事本文の表示を確認するためのサンプルです．</p>
      <h2>見出し</h2>
      <p>フィード名や公開日時と一緒に，本文をスクロールできます．</p>
      <p><a href="https://example.com">リンクの例</a></p>
      """,
    publishedAt: "2026-12-10T08:00:00Z",
    isRead: false,
    version: 0
  )

  #Preview("記事詳細") {
    let model = ReaderModel(previewArticles: [detailPreviewArticle])
    return UINavigationController(
      rootViewController: ArticleDetailController(model: model, articleID: 1))
  }

  #Preview("記事が見つからない場合") {
    let model = ReaderModel(previewArticles: [])
    return UINavigationController(
      rootViewController: ArticleDetailController(model: model, articleID: 1))
  }

  #Preview("記事の読み込み失敗") {
    let model = ReaderModel(previewArticles: [detailPreviewArticle])
    return UINavigationController(
      rootViewController: ArticleDetailController(
        model: model, articleID: 1, initialState: .fallback))
  }
#endif
