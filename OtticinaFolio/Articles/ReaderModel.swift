import Combine
import Foundation

@MainActor
final class ReaderModel: ObservableObject {
  @Published private(set) var snapshot: FeedSnapshot?
  @Published var errorMessage: String?
  @Published private(set) var articleCache = ArticleCache(
    articles: [], pending: [], categoryIDsByFeed: [:])
  @Published private(set) var isSyncing = false

  private let sessionModel: SessionModel?
  private let cacheStore = ReaderCacheStore()
  /// プレビュー用にファイルに永続化しない手段を設ける
  private let persistenceEnabled: Bool
  private var generation = UUID()
  private var isRefreshing = false

  init(sessionModel: SessionModel) {
    self.sessionModel = sessionModel
    persistenceEnabled = true
    do {
      // 永続化されたデータを読み込む
      if let session = sessionModel.session {
        if let cached = try cacheStore.load(serverURL: session.serverURL) {
          snapshot = cached.snapshot
          articleCache = cached.articles
        }
      }
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  /// プレビュー用のコンストラクタ
  #if DEBUG
    init(previewArticles: [Article]) {
      sessionModel = nil
      persistenceEnabled = false
      articleCache = ArticleCache(articles: previewArticles, pending: [], categoryIDsByFeed: [:])
      snapshot = FeedSnapshot(
        unreadCount: previewArticles.filter { !$0.isRead }.count,
        categories: [], feeds: [], syncedAt: .now)
    }

    init(previewSnapshot: FeedSnapshot?, errorMessage: String? = nil) {
      sessionModel = nil
      persistenceEnabled = false
      snapshot = previewSnapshot
      self.errorMessage = errorMessage
    }
  #endif

  /// メモリ上のデータと永続化データを削除する
  func clear() throws {
    if persistenceEnabled {
      try cacheStore.delete()
    }
    generation = UUID()
    isRefreshing = false
    isSyncing = false
    articleCache = ArticleCache(articles: [], pending: [], categoryIDsByFeed: [:])
    snapshot = nil
    errorMessage = nil
  }

  // フィード・記事をサーバと同期する
  func refreshFeeds() async {
    guard !isRefreshing, let sessionModel, let session = sessionModel.session else { return }
    isRefreshing = true
    isSyncing = true
    let current = generation
    defer {
      if current == generation {
        isRefreshing = false
        isSyncing = false
      }
    }
    do {
      let tokens = try await sessionModel.refreshTokensIfNeeded()
      guard current == generation else { return }
      let api = FolioAPI(baseURL: session.serverURL)
      // 既読状態を同期する
      guard
        try await syncPendingReadStates(
          api: api, accessToken: tokens.accessToken, generation: current)
      else {
        return
      }
      // サーバからフィード・記事を取得して同期する
      async let feeds = api.feeds(accessToken: tokens.accessToken)
      async let articles = api.articles(accessToken: tokens.accessToken)
      let (response, fetchedArticles) = try await (feeds, articles)
      guard current == generation else { return }
      let result = response.snapshot()
      let updated = ArticleCache(
        articles: fetchedArticles, pending: [], categoryIDsByFeed: response.categoryIDsByFeed)
      try saveCache(snapshot: result, articles: updated)
      articleCache = updated
      snapshot = result
      errorMessage = nil
    } catch {
      guard current == generation else { return }
      errorMessage = error.localizedDescription
    }
  }

  /// 既読状態の同期待ち記事を1000件単位で同期する
  private func syncPendingReadStates(
    api: FolioAPI, accessToken: String, generation current: UUID
  ) async throws -> Bool {
    while !articleCache.pending.isEmpty {
      let batch = Array(articleCache.pending.prefix(1000))
      let results = try await api.updateReadStates(batch, accessToken: accessToken)
      guard current == generation else { return false }
      guard results.count == batch.count else { throw APIError.invalidResponse }
      var updated = articleCache
      let hasConflict = try applyReadResults(results, batch: batch, to: &updated)
      try saveCache(snapshot: snapshot, articles: updated)
      articleCache = updated
      if hasConflict { throw SyncError.conflict }
    }
    return true
  }

  /// 既読状態の同期結果をローカルのデータに反映する
  private func applyReadResults(
    _ results: [FolioAPI.ReadResult], batch: [PendingRead], to updated: inout ArticleCache
  ) throws -> Bool {
    var hasConflict = false
    for result in results {
      guard let pending = batch.first(where: { $0.id == result.id }) else {
        throw APIError.invalidResponse
      }
      if result.status == "ok", result.isRead == pending.isRead, let version = result.version {
        // 正常に同期された同期待ちを削除する
        if let index = updated.articles.firstIndex(where: { $0.id == result.id }) {
          updated.articles[index].version = version
        }
        updated.pending.removeAll { $0.id == result.id }
      } else {
        // コンフリクト発生を記録する
        if result.status == "conflict", let version = result.version {
          if let index = updated.pending.firstIndex(where: { $0.id == result.id }) {
            updated.pending[index].version = version
          }
        }
        hasConflict = true
      }
    }
    return hasConflict
  }

  /// 記事リストの種別と識別子に一致する記事一覧を取得する
  func articles(in scope: ArticleScope) -> [Article] {
    articleCache.articles.filter { article in
      switch scope {
      case .all: return true
      case .feed(let id, _): return article.feedID == id
      case .category(let id, _):
        return articleCache.categoryIDsByFeed[article.feedID, default: []].contains(id)
      }
    }
  }

  /// 記事の既読状態を変更する
  func setRead(_ read: Bool, ids: [Int]) {
    guard !isSyncing else { return }
    var updated = articleCache
    var updatedSnapshot = snapshot
    for id in ids {
      guard let index = updated.articles.firstIndex(where: { $0.id == id }),
        updated.articles[index].isRead != read
      else { continue }
      let article = updated.articles[index]
      updated.articles[index].isRead = read
      // 同期待ちリストに追加する
      if let pendingIndex = updated.pending.firstIndex(where: { $0.id == id }) {
        updated.pending[pendingIndex].isRead = read
      } else {
        updated.pending.append(PendingRead(id: id, isRead: read, version: article.version))
      }
      // 未読数の更新
      updatedSnapshot = adjustCounts(updatedSnapshot, feedID: article.feedID, delta: read ? -1 : 1)
    }
    do {
      try saveCache(snapshot: updatedSnapshot, articles: updated)
      articleCache = updated
      snapshot = updatedSnapshot
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  /// フィード一覧の未読数を更新する
  private func adjustCounts(_ current: FeedSnapshot?, feedID: Int, delta: Int) -> FeedSnapshot? {
    guard let current else { return nil }
    let categoryIDs = articleCache.categoryIDsByFeed[feedID, default: []]
    func adjusted(_ item: FeedSnapshot.Item, matches: Bool) -> FeedSnapshot.Item {
      .init(
        id: item.id, title: item.title,
        unreadCount: matches ? max(0, item.unreadCount + delta) : item.unreadCount)
    }
    return FeedSnapshot(
      unreadCount: max(0, current.unreadCount + delta),
      categories: current.categories.map {
        adjusted($0, matches: Int($0.id).map { categoryIDs.contains($0) } ?? false)
      },
      feeds: current.feeds.map { adjusted($0, matches: Int($0.id) == feedID) },
      syncedAt: current.syncedAt)
  }

  /// フィード・記事を永続化する
  private func saveCache(snapshot: FeedSnapshot?, articles: ArticleCache) throws {
    guard persistenceEnabled else { return }
    guard let session = sessionModel?.session else { throw APIError.unauthorized }
    do {
      try cacheStore.save(
        ReaderCache(serverURL: session.serverURL, snapshot: snapshot, articles: articles))
    } catch {
      throw CacheError.saveFailed
    }
  }

}

enum SyncError: LocalizedError {
  case conflict
  var errorDescription: String? {
    String(
      localized: "Read status changed on the server. Refresh again to send this device's changes.")
  }
}

enum CacheError: LocalizedError {
  case saveFailed
  var errorDescription: String? { String(localized: "Unable to save article data.") }
}
