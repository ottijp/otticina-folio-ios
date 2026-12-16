import Foundation

/// 記事のリード文
enum ArticleExcerpt {
  private static let hiddenContent = expression(
    pattern: "<!--.*?-->|<(script|style)\\b[^>]*>.*?</\\1\\s*>",
    options: [.caseInsensitive, .dotMatchesLineSeparators]
  )
  private static let tags = expression(pattern: "<[^>]*>")
  private static let entities = expression(
    pattern: "&(#x[0-9a-fA-F]+|#[0-9]+|[a-zA-Z][a-zA-Z0-9]+);")
  private static let namedEntities: [String: String] = [
    "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ",
    "mdash": "—", "ndash": "–", "hellip": "…", "rsquo": "’", "lsquo": "‘",
    "rdquo": "”", "ldquo": "“", "copy": "©", "reg": "®",
  ]

  /// 不正な正規表現は開発時エラーとして正規表現オブジェクトを生成する
  private static func expression(
    pattern: String, options: NSRegularExpression.Options = []
  ) -> NSRegularExpression {
    do {
      return try NSRegularExpression(pattern: pattern, options: options)
    } catch {
      preconditionFailure("Invalid regular expression: \(pattern): \(error)")
    }
  }

  /// htmlからプレーン表示用のテキストを作る
  static func make(from html: String) -> String {
    // 非表示コンテンツの除去
    let withoutHiddenContent = replaceMatches(in: html, using: hiddenContent, with: " ")
    // タグの除去
    let withoutTags = replaceMatches(in: withoutHiddenContent, using: tags, with: " ")
    // HTMLエンティティを検索する．
    let range = NSRange(withoutTags.startIndex..., in: withoutTags)
    let matches = entities.matches(in: withoutTags, range: range)
    var result = withoutTags
    // 後ろから置き換えることで，未処理の一致位置がずれないようにする
    for match in matches.reversed() {
      // キャプチャグループから&と;を除いた名前を取り出し，一致全体を置換対象とする．
      guard let entityRange = Range(match.range(at: 1), in: result),
        let fullRange = Range(match.range, in: result)
      else { continue }
      let entity = String(result[entityRange])
      let replacement: String?
      // 数値文字参照は16進数または10進数のUnicodeスカラーとして変換する．
      if entity.hasPrefix("#x") {
        replacement = UInt32(entity.dropFirst(2), radix: 16).flatMap { UnicodeScalar($0) }.map {
          String($0)
        }
      } else if entity.hasPrefix("#") {
        replacement = UInt32(entity.dropFirst()).flatMap { UnicodeScalar($0) }.map { String($0) }
      } else {
        // 名前付きエンティティは対応表から引く．未対応のものはそのまま残す．
        replacement = namedEntities[entity]
      }
      if let replacement { result.replaceSubrange(fullRange, with: replacement) }
    }
    // 連続する空白や改行を半角スペース一つにまとめ，前後の空白も取り除く．
    return result.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  /// 文字列全体から正規表現に一致する部分を検索し，指定されたテンプレートで置き換える．
  private static func replaceMatches(
    in text: String, using expression: NSRegularExpression, with replacement: String
  ) -> String {
    expression.stringByReplacingMatches(
      in: text, range: NSRange(text.startIndex..., in: text), withTemplate: replacement)
  }
}
