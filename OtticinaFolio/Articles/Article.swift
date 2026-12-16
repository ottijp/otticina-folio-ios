import Foundation

/// 記事
struct Article: Codable, Identifiable {
  let id: Int
  let feedID: Int
  let feedTitle: String
  let title: String
  let url: URL?
  let content: String
  let publishedAt: String?
  var isRead: Bool
  var version: Int

  enum CodingKeys: String, CodingKey {
    case id, title, url, content
    case feedID = "feed_id"
    case feedTitle = "feed_title"
    case publishedAt = "published_at"
    case isRead = "is_read"
    case version = "read_version"
  }

  var publicationDate: Date? {
    guard let publishedAt else { return nil }
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.date(from: publishedAt) ?? ISO8601DateFormatter().date(from: publishedAt)
  }

  var plainText: String {
    ArticleExcerpt.make(from: content)
  }
}

/// 記事一覧のスコープ
enum ArticleScope: Hashable {
  /// すべて
  case all
  /// カテゴリ内のフィードの位全記事
  case category(id: Int, title: String)
  /// フィードの記事
  case feed(id: Int, title: String)

  var title: String {
    switch self {
    case .all: return "All"
    case .category(_, let title), .feed(_, let title): return title
    }
  }
}

/// 未同期の既読・未読状態
struct PendingRead: Codable {
  let id: Int
  var isRead: Bool
  var version: Int
}

/// 端末キャッシュしている記事の情報
struct ArticleCache: Codable {
  var articles: [Article]
  var pending: [PendingRead]
  var categoryIDsByFeed: [Int: [Int]]
}
