import Foundation

/// サーバと同期した時点でのスナップショット
struct FeedSnapshot: Codable {
  struct Item: Codable, Identifiable {
    let id: String
    let title: String
    let unreadCount: Int
  }

  /// 全体の未読数
  let unreadCount: Int
  /// カテゴリリスト
  let categories: [Item]
  /// フィードリスト
  let feeds: [Item]
  /// 同期した時刻
  let syncedAt: Date
}
