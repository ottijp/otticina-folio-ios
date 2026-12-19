import UIKit

/// 記事のメタデータと本文を表示するHTMLを生成する
enum ArticleHTML {
  static func make(article: Article, fallback: Bool = false) -> String {
    let title = escape(article.title)
    let titleHTML: String
    if let url = article.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
      titleHTML = "<a href=\"\(escape(url.absoluteString))\">\(title)</a>"
    } else {
      titleHTML = title
    }
    let date =
      article.publicationDate.map {
        $0.formatted(date: .abbreviated, time: .shortened)
      } ?? ""

    let content = fallback ? fallbackContent(article.content) : article.content
    let lightAccent = cssColor(.tintColor, style: .light)
    let darkAccent = cssColor(.tintColor, style: .dark)
    let lightDanger = cssColor(FolioStyle.danger, style: .light)
    let darkDanger = cssColor(FolioStyle.danger, style: .dark)
    // スクロールバーの位置が適切になるようにmarginはbodyのcssとして付ける
    return """
      <!doctype html>
      <html><head><meta name="viewport" content="width=device-width, initial-scale=1">
      <style>
      :root { color-scheme: light dark; --accent-color: \(lightAccent); --danger-color: \(lightDanger); }
      @media (prefers-color-scheme: dark) {
        :root { --accent-color: \(darkAccent); --danger-color: \(darkDanger); }
      }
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
      main > .load-error-notice { font: -apple-system-footnote; color: var(--danger-color); }
      a { color: var(--accent-color); text-decoration: none; }
      img, video, iframe { max-width: 100%; height: auto; }
      pre { white-space: pre-wrap; }
      </style></head><body>
      <header><div class="feed">\(escape(article.feedTitle))</div>
      <h1>\(titleHTML)</h1><time>\(escape(date))</time></header>
      <hr class="divider">
      <main>\(content)</main></body></html>
      """
  }

  /// fallbackモードではタグを除去したexcerptをテキストとして表示する．
  private static func fallbackContent(_ content: String) -> String {
    let notice = escape(String(localized: "Unable to display article content."))
    let excerpt = escape(ArticleExcerpt.make(from: content))
    let message = "<p class=\"load-error-notice\">\(notice)</p>"
    let body = "<p style=\"white-space: pre-wrap\">\(excerpt)</p>"
    return message + body
  }

  /// 文字列をHTML内に置くためにエスケーピングする
  private static func escape(_ value: String) -> String {
    value.replacingOccurrences(of: "&", with: "&amp;")
      .replacingOccurrences(of: "<", with: "&lt;")
      .replacingOccurrences(of: ">", with: "&gt;")
      .replacingOccurrences(of: "\"", with: "&quot;")
      .replacingOccurrences(of: "'", with: "&#39;")
  }

  /// ライトモード・ダークモードを考慮してUIColorをcssの色コードに変換する
  private static func cssColor(_ color: UIColor, style: UIUserInterfaceStyle) -> String {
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
