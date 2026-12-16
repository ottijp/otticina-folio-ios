import SwiftUI
import UIKit
import WebKit

struct ArticleDetailView: View {
  @EnvironmentObject private var model: ReaderModel
  let articleID: Int
  @State private var didMarkRead = false

  private var article: Article? { model.articleCache.articles.first { $0.id == articleID } }

  var body: some View {
    Group {
      if let article {
        ArticleWebView(article: article)
          .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
              Button(
                article.isRead ? "Make unread" : "Make read",
                systemImage: article.isRead ? "circlebadge" : "circlebadge.fill"
              ) {
                model.setRead(!article.isRead, ids: [article.id])
              }
              .disabled(model.isSyncing)
              .tint(article.isRead ? nil : FolioStyle.accent)
              if let url = article.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                ShareLink(item: url)
              }
            }
          }
      } else {
        ContentUnavailableView("Article not found", systemImage: "doc.text")
      }
    }
    .navigationBarTitleDisplayMode(.inline)
    .toolbarBackground(.visible, for: .navigationBar)
    .onAppear { markReadIfNeeded() }
    .onChange(of: model.isSyncing) { _, _ in markReadIfNeeded() }
  }

  /// 未読の場合に既読にする
  private func markReadIfNeeded() {
    guard !didMarkRead, !model.isSyncing, let article else { return }
    didMarkRead = true
    if !article.isRead { model.setRead(true, ids: [article.id]) }
  }
}

/// メタデータと記事本文を含むビュー
private struct ArticleWebView: View {
  enum LoadState {
    /// フィードのHTMLをレンダリングしている状態
    case normal
    /// フィードのHTMLがレンダリングできずタグを除いたテキストでレンダリングしている状態
    case fallback
    /// fallbackもレンダリングできない状態
    case failed
  }

  let article: Article
  @State private var loadState: LoadState

  init(article: Article, initialState: LoadState = .normal) {
    self.article = article
    _loadState = State(initialValue: initialState)
  }

  var body: some View {
    if loadState == .failed {
      ContentUnavailableView("Unable to display article content.", systemImage: "doc.text")
    } else {
      ArticleWebContentView(article: article, showFallback: loadState == .fallback) {
        // 読み込みが失敗するごとに normal → fallback → failed と遷移させる
        loadState = loadState == .normal ? .fallback : .failed
      }
      .id(loadState)
    }
  }
}

private struct ArticleWebContentView: View {
  let article: Article
  let showFallback: Bool
  let onLoadFailure: () -> Void

  @State private var page: WebPage = {
    var configuration = WebPage.Configuration()
    configuration.defaultNavigationPreferences.allowsContentJavaScript = false
    return WebPage(configuration: configuration, navigationDecider: ArticleNavigationDecider())
  }()

  var body: some View {
    WebView(page)
      .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
      .task(id: LoadKey(document: document, baseURL: article.url)) {
        let navigations = page.navigations
        _ = page.load(html: document, baseURL: article.url ?? URL(string: "about:blank")!)
        do {
          for try await _ in navigations {}
        } catch {
          guard !Task.isCancelled, (error as NSError).code != NSURLErrorCancelled else { return }
          onLoadFailure()
        }
      }
  }

  private struct LoadKey: Hashable {
    let document: String
    let baseURL: URL?
  }

  private var document: String {
    let title = escapeHTML(article.title)
    let titleHTML: String
    if let url = article.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
      titleHTML = "<a href=\"\(escapeHTML(url.absoluteString))\">\(title)</a>"
    } else {
      titleHTML = title
    }
    let date =
      article.publicationDate.map {
        $0.formatted(date: .abbreviated, time: .shortened)
      } ?? ""
    let content: String
    if showFallback {
      let notice = escapeHTML(String(localized: "Unable to display article content."))
      let excerpt = escapeHTML(ArticleExcerpt.make(from: article.content))
      content =
        "<p class=\"load-error-notice\">\(notice)</p><p style=\"white-space: pre-wrap\">\(excerpt)</p>"
    } else {
      content = article.content
    }
    let accent = UIColor(FolioStyle.accent)
    let lightAccent = cssColor(accent, style: .light)
    let darkAccent = cssColor(accent, style: .dark)
    // スクロールバーの位置が適切になるようにmarginはbodyのcssとして付ける
    return """
      <!doctype html>
      <html><head><meta name="viewport" content="width=device-width, initial-scale=1">
      <style>
      :root { color-scheme: light dark; --accent-color: \(lightAccent); }
      @media (prefers-color-scheme: dark) { :root { --accent-color: \(darkAccent); } }
      body {
        font: -apple-system-body; color: -apple-system-label; background: -apple-system-background;
        margin: \(FolioStyle.Spacing.sm)px; overflow-wrap: anywhere;
      }
      body > header { display: flex; flex-direction: column; gap: \(FolioStyle.Spacing.xs)px; }
      body > header .feed { font: -apple-system-subheadline; color: -apple-system-secondary-label; margin: 0 }
      body > header h1 { font: -apple-system-title2; font-weight: bold; text-align: start; margin: 0; }
      body > header h1 a { color: inherit; }
      body > header time { display: block; font: -apple-system-footnote;
        color: -apple-system-secondary-label; margin: 0; }
      body > hr { border: none; height: 1px; background-color: -apple-system-separator;
        margin-block: \(FolioStyle.Spacing.sm)px; }
      main > .load-error-notice { font: -apple-system-footnote; color: -apple-system-secondary-label; }
      a { color: var(--accent-color); text-decoration: none; }
      img, video, iframe { max-width: 100%; height: auto; }
      pre { white-space: pre-wrap; }
      </style></head><body>
      <header><div class="feed">\(escapeHTML(article.feedTitle))</div>
      <h1>\(titleHTML)</h1><time>\(escapeHTML(date))</time></header>
      <hr class="divider">
      <main>\(content)</main></body></html>
      """
  }

  /// 文字列をHTML内に置くためのエスケーピング
  private func escapeHTML(_ value: String) -> String {
    value.replacingOccurrences(of: "&", with: "&amp;")
      .replacingOccurrences(of: "<", with: "&lt;")
      .replacingOccurrences(of: ">", with: "&gt;")
      .replacingOccurrences(of: "\"", with: "&quot;")
      .replacingOccurrences(of: "'", with: "&#39;")
  }

  /// カラーモードを考慮してUIColorをcssの色コードに変換する
  private func cssColor(_ color: UIColor, style: UIUserInterfaceStyle) -> String {
    let resolved = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    guard resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else {
      return "-webkit-link"
    }
    return String(
      format: "#%02x%02x%02x%02x",
      Int((red * 255).rounded()), Int((green * 255).rounded()),
      Int((blue * 255).rounded()), Int((alpha * 255).rounded())
    )
  }
}

/// ページ内で起きた画面遷移の許可を決定する
private struct ArticleNavigationDecider: WebPage.NavigationDeciding {
  func decidePolicy(
    for action: WebPage.NavigationAction,
    preferences: inout WebPage.NavigationPreferences
  ) async -> WKNavigationActionPolicy {
    guard action.navigationType == .linkActivated else { return .allow }
    if let url = action.request.url {
      if ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
        await UIApplication.shared.open(url)
      }
    }
    return .cancel
  }
}

#if DEBUG
  #Preview("記事詳細") {
    let article = Article(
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

    NavigationStack {
      ArticleDetailView(articleID: article.id)
    }
    .environmentObject(ReaderModel(previewArticles: [article]))
  }

  #Preview("記事が見つからない場合") {
    NavigationStack {
      ArticleDetailView(articleID: 1)
    }
    .environmentObject(ReaderModel(previewArticles: []))
  }

  #Preview("記事の読み込み失敗") {
    let article = Article(
      id: 1,
      feedID: 1,
      feedTitle: "Swift ニュース",
      title: "読みやすい記事画面を作る",
      url: URL(string: "https://example.com/article"),
      content: "<p>記事の読み込みに失敗した場合はプレーンテキストで表示します．</p>",
      publishedAt: "2026-12-10T08:00:00Z",
      isRead: true,
      version: 0
    )

    NavigationStack {
      ArticleWebView(article: article, initialState: .fallback)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.visible, for: .navigationBar)
    }
  }
#endif
