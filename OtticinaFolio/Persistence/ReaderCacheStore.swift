import Foundation

struct ReaderCache: Codable {
  let serverURL: URL
  var snapshot: FeedSnapshot?
  var articles: ArticleCache
}

/// フィード・記事キャッシュの永続化ストア
struct ReaderCacheStore {
  private var fileURL: URL {
    get throws {
      let directory = try FileManager.default.url(
        for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      return directory.appendingPathComponent("reader-cache.json")
    }
  }

  /// キャッシュを読み込む
  func load(serverURL: URL) throws -> ReaderCache? {
    let url = try fileURL
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    let cache = try JSONDecoder().decode(ReaderCache.self, from: Data(contentsOf: url))
    return cache.serverURL == serverURL ? cache : nil
  }

  /// キャッシュを保存する
  func save(_ cache: ReaderCache) throws {
    let data = try JSONEncoder().encode(cache)
    try data.write(to: fileURL, options: .atomic)
  }

  /// キャッシュを削除する
  func delete() throws {
    let url = try fileURL
    if FileManager.default.fileExists(atPath: url.path) {
      try FileManager.default.removeItem(at: url)
    }
  }
}
