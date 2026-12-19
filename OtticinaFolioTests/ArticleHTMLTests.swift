import XCTest
@testable import OtticinaFolio

@MainActor
final class ArticleHTMLTests: XCTestCase {
  func testEscapesMetadataAndKeepsArticleHTML() {
    let article = Article(
      id: 1, feedID: 1, feedTitle: "Feed & <news>", title: "A < B & C",
      url: URL(string: "https://example.com/article?first=1&second=2"),
      content: "<p>Body <strong>text</strong></p>", publishedAt: nil, isRead: false, version: 0)

    let html = ArticleHTML.make(article: article)

    XCTAssertTrue(html.contains("Feed &amp; &lt;news&gt;"))
    XCTAssertTrue(html.contains("A &lt; B &amp; C"))
    XCTAssertTrue(html.contains("first=1&amp;second=2"))
    XCTAssertTrue(html.contains("<p>Body <strong>text</strong></p>"))
  }

  func testFallbackEscapesExcerptInsteadOfRenderingArticleMarkup() {
    let article = Article(
      id: 1, feedID: 1, feedTitle: "Feed", title: "Title", url: nil,
      content: "<p>Text &lt;example&gt;</p><script>bad()</script>",
      publishedAt: nil, isRead: false, version: 0)

    let html = ArticleHTML.make(article: article, fallback: true)

    XCTAssertTrue(html.contains("Text &lt;example&gt;"))
    XCTAssertFalse(html.contains("<script>"))
    XCTAssertFalse(html.contains("bad()"))
  }
}
