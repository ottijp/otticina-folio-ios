import Foundation

/// 認証トークン
struct Tokens: Codable {
  var accessToken: String
  var refreshToken: String
  var accessExpiry: Date
  var refreshExpiry: Date
}

/// フィードレスポンス
struct FeedResponse: Decodable {
  struct Category: Decodable {
    let id: Int
    let name: String
  }
  struct Feed: Decodable {
    let id: Int
    let title: String
    let unreadCount: Int
    let categoryIds: [Int]
  }
  let categories: [Category]
  let feeds: [Feed]

  var categoryIDsByFeed: [Int: [Int]] {
    Dictionary(uniqueKeysWithValues: feeds.map { ($0.id, $0.categoryIds) })
  }

  func snapshot() -> FeedSnapshot {
    FeedSnapshot(
      unreadCount: feeds.reduce(0) { $0 + $1.unreadCount },
      categories: categories.map { category in
        .init(
          id: String(category.id), title: category.name,
          unreadCount: feeds.filter { $0.categoryIds.contains(category.id) }.reduce(0) {
            $0 + $1.unreadCount
          })
      },
      feeds: feeds.map { .init(id: String($0.id), title: $0.title, unreadCount: $0.unreadCount) },
      syncedAt: Date()
    )
  }
}

/// APIエラー
enum APIError: LocalizedError {
  case invalidURL, unauthorized, server, invalidResponse

  var errorDescription: String? {
    switch self {
    case .invalidURL:
      #if DEBUG
        return String(localized: "Enter an HTTP or HTTPS server URL.")
      #else
        return String(localized: "Enter an HTTPS server URL.")
      #endif
    case .unauthorized:
      return String(localized: "Authentication failed. Check your login credentials.")
    case .server: return String(localized: "Unable to communicate with the server.")
    case .invalidResponse: return String(localized: "Unable to read the server response.")
    }
  }
}

struct FolioAPI {
  let baseURL: URL
  private struct Login: Encodable { let loginSecret: String }
  private struct Refresh: Encodable { let refreshToken: String }
  private struct Issued: Decodable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: TimeInterval
    let refreshExpiresIn: TimeInterval
  }
  private struct Access: Decodable {
    let accessToken: String
    let expiresIn: TimeInterval
  }
  private struct Renewal: Decodable {
    let refreshToken: String
    let refreshExpiresIn: TimeInterval
  }
  private struct ArticlePage: Decodable { let items: [Article] }
  struct ReadResult: Decodable {
    let id: Int
    let status: String
    let isRead: Bool?
    let version: Int?
  }
  private struct ReadResponse: Decodable { let results: [ReadResult] }
  private struct ReadBody: Encodable { let updates: [PendingRead] }

  static func serverURL(_ value: String) throws -> URL {
    #if DEBUG
      let allowedSchemes = ["https", "http"]
    #else
      let allowedSchemes = ["https"]
    #endif
    guard
      let components = URLComponents(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
      let scheme = components.scheme?.lowercased(), allowedSchemes.contains(scheme),
      let host = components.host, !host.isEmpty,
      components.user == nil, components.password == nil, components.query == nil,
      components.fragment == nil,
      let url = components.url
    else { throw APIError.invalidURL }
    return url
  }

  /// ログインする
  func login(secret: String) async throws -> Tokens {
    let start = Date()
    let issued: Issued = try await post("api/token", body: Login(loginSecret: secret))
    return Tokens(
      accessToken: issued.accessToken,
      refreshToken: issued.refreshToken,
      accessExpiry: start.addingTimeInterval(issued.expiresIn),
      refreshExpiry: start.addingTimeInterval(issued.refreshExpiresIn))
  }

  /// アクセストークンの更新
  func refreshAccess(_ tokens: Tokens) async throws -> Tokens {
    let start = Date()
    let result: Access = try await post(
      "api/token/refresh", body: Refresh(refreshToken: tokens.refreshToken))
    var updated = tokens
    updated.accessToken = result.accessToken
    updated.accessExpiry = start.addingTimeInterval(result.expiresIn)
    return updated
  }

  /// リフレッシュトークンの更新
  func renewRefresh(_ tokens: Tokens) async throws -> Tokens {
    let start = Date()
    let result: Renewal = try await post(
      "api/token/renew", body: Refresh(refreshToken: tokens.refreshToken))
    var updated = tokens
    updated.refreshToken = result.refreshToken
    updated.refreshExpiry = start.addingTimeInterval(result.refreshExpiresIn)
    return updated
  }

  /// フィードリストの取得
  func feeds(accessToken: String) async throws -> FeedResponse {
    let request = authorizedRequest(
      url: baseURL.appendingPathComponent("api/feeds"), accessToken: accessToken)
    return try await send(request)
  }

  /// 未読記事を古い順に最大500件取得する
  func articles(accessToken: String) async throws -> [Article] {
    guard
      var components = URLComponents(
        url: baseURL.appendingPathComponent("api/articles"), resolvingAgainstBaseURL: false)
    else { throw APIError.invalidURL }
    components.queryItems = [
      URLQueryItem(name: "unread", value: "true"),
      URLQueryItem(name: "limit", value: "500"),
    ]
    guard let url = components.url else { throw APIError.invalidURL }
    let request = authorizedRequest(url: url, accessToken: accessToken)
    let page: ArticlePage = try await send(request)
    return page.items
  }

  /// 既読・未読ステータスの更新
  func updateReadStates(
    _ updates: [PendingRead], accessToken: String
  ) async throws -> [ReadResult] {
    var request = authorizedRequest(
      url: baseURL.appendingPathComponent("api/articles/read"), accessToken: accessToken)
    request.httpMethod = "PUT"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try JSONEncoder().encode(ReadBody(updates: updates))
    let response: ReadResponse = try await send(request)
    return response.results
  }

  /// 認証済リクエストの生成
  private func authorizedRequest(url: URL, accessToken: String) -> URLRequest {
    var request = URLRequest(url: url)
    request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
    return request
  }

  private func post<Body: Encodable, Response: Decodable>(
    _ path: String, body: Body
  ) async throws -> Response {
    var request = URLRequest(url: baseURL.appendingPathComponent(path))
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try JSONEncoder().encode(body)
    return try await send(request)
  }

  private func send<Response: Decodable>(_ request: URLRequest) async throws -> Response {
    let (data, response) = try await URLSession.shared.data(for: request)
    guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
    if http.statusCode == 401 { throw APIError.unauthorized }
    guard (200..<300).contains(http.statusCode) else { throw APIError.server }
    do { return try JSONDecoder().decode(Response.self, from: data) } catch {
      throw APIError.invalidResponse
    }
  }
}
