import Combine
import Foundation

@MainActor
final class SessionModel: ObservableObject {
  @Published var serverURL = ""
  @Published private(set) var session: Session?
  @Published private(set) var isLoading = false
  @Published var errorMessage: String?

  private let store = SessionStore()
  private var generation = UUID()
  private var tokenTask: Task<Tokens, Error>?
  private var timer: Task<Void, Never>?

  init() {
    do {
      session = try store.load()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  /// 認証を行いトークンを取得する
  func authenticate(serverURL: String, secret: String) async -> Session? {
    guard !isLoading else { return nil }
    self.serverURL = serverURL
    isLoading = true
    errorMessage = nil
    defer { isLoading = false }
    do {
      let url = try FolioAPI.serverURL(serverURL)
      let tokens = try await FolioAPI(baseURL: url).login(secret: secret)
      return Session(serverURL: url, tokens: tokens)
    } catch {
      errorMessage = error.localizedDescription
      return nil
    }
  }

  /// セッションをストアに保存し，トークンの更新タイマを開始する
  func startSession(_ newSession: Session) throws {
    try store.save(newSession)
    generation = UUID()
    session = newSession
    scheduleRenewal()
  }

  /// セッションや認証情報を破棄し，トークンの更新タイマを停止する
  func logout() throws {
    try store.delete()
    generation = UUID()
    timer?.cancel()
    tokenTask?.cancel()
    tokenTask = nil
    session = nil
    errorMessage = nil
  }

  /// トークン更新タイマを再開する
  func resumeTokenRenewal() {
    guard session != nil else { return }
    scheduleRenewal()
    let current = generation
    Task {
      // トークン更新が必要ならすぐ行う
      do { _ = try await refreshTokensIfNeeded() } catch {
        if current == generation {
          errorMessage = error.localizedDescription
          scheduleRetry()
        }
      }
    }
  }

  /// 期限の近いトークンを更新する
  func refreshTokensIfNeeded() async throws -> Tokens {
    // すでに更新処理中なら結果を待って返す
    if let tokenTask { return try await tokenTask.value }

    guard let session else { throw APIError.unauthorized }
    let current = generation
    let task = Task<Tokens, Error> {
      let api = FolioAPI(baseURL: session.serverURL)
      var tokens = session.tokens
      // リフレッシュトークンの期限が7日を切ったら更新する
      if tokens.refreshExpiry.timeIntervalSinceNow < 7 * 24 * 60 * 60 {
        tokens = try await api.renewRefresh(tokens)
      }
      // アクセストークンの期限が2分を切ったら更新する
      if tokens.accessExpiry.timeIntervalSinceNow < 120 {
        tokens = try await api.refreshAccess(tokens)
      }
      return tokens
    }
    tokenTask = task
    do {
      // 更新処理を実行する
      let tokens = try await task.value
      // 他の更新処理が先行していたら終了する
      guard current == generation else { throw CancellationError() }
      // セッション情報を更新する
      let updated = Session(serverURL: session.serverURL, tokens: tokens)
      try store.save(updated)
      self.session = updated
      tokenTask = nil
      // 次回の更新をスケジュールする
      scheduleRenewal()

      return tokens
    } catch {
      if current == generation { tokenTask = nil }
      throw error
    }
  }

  /// トークンの更新をスケジュールする
  private func scheduleRenewal() {
    timer?.cancel()
    guard let tokens = session?.tokens else { return }
    let next = min(
      tokens.accessExpiry.addingTimeInterval(-120),
      tokens.refreshExpiry.addingTimeInterval(-7 * 24 * 60 * 60))
    let delay = max(1, next.timeIntervalSinceNow)
    timer = Task { [weak self] in
      try? await Task.sleep(for: .seconds(delay))
      guard !Task.isCancelled, let self else { return }
      do { _ = try await self.refreshTokensIfNeeded() } catch {
        guard !Task.isCancelled, self.session != nil else { return }
        self.errorMessage = error.localizedDescription
        self.scheduleRetry()
      }
    }
  }

  /// 一定期間待ってトークン更新を再スケジュールする
  private func scheduleRetry() {
    timer?.cancel()
    timer = Task { [weak self] in
      try? await Task.sleep(for: .seconds(60))
      guard !Task.isCancelled, let self else { return }
      self.resumeTokenRenewal()
    }
  }
}
