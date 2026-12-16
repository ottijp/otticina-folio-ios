import XCTest
@testable import OtticinaFolio

final class ArticleExcerptTests: XCTestCase {
  func testRemovesHiddenContentAndNormalizesWhitespace() {
    let html = """
      <p>  First\n line </p><!-- hidden -->
      <SCRIPT>ignored\ntext</SCRIPT><style>.hidden { display: none; }</style>
      <p>Second&nbsp; line</p>
      """

    XCTAssertEqual(ArticleExcerpt.make(from: html), "First line Second line")
  }

  func testDecodesEntitiesAroundMultibyteCharacters() {
    let html = "😀 &amp; 日本語 &#x1F680; &#12354; &lt;tag&gt;"

    XCTAssertEqual(ArticleExcerpt.make(from: html), "😀 & 日本語 🚀 あ <tag>")
  }

  func testKeepsUnknownAndInvalidEntities() {
    let html = "&unknown; &#99999999; &#xD800; &amp;"

    XCTAssertEqual(ArticleExcerpt.make(from: html), "&unknown; &#99999999; &#xD800; &")
  }

  func testDoesNotDecodeNestedEntitiesTwice() {
    XCTAssertEqual(ArticleExcerpt.make(from: "&amp;lt;"), "&lt;")
  }

  func testEmptyAndWhitespaceOnlyContent() {
    XCTAssertEqual(ArticleExcerpt.make(from: ""), "")
    XCTAssertEqual(ArticleExcerpt.make(from: " \n<p>\t</p> "), "")
  }
}
