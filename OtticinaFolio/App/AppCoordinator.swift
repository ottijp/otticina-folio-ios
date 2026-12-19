import UIKit

/// セッションに応じた画面とリーダー内の画面遷移を管理する．
final class AppCoordinator {
  private let window: UIWindow
  private let sessionModel: SessionModel
  private let readerModel: ReaderModel
  private weak var navigation: UINavigationController?

  init(window: UIWindow) {
    self.window = window
    let sessionModel = SessionModel()
    self.sessionModel = sessionModel
    readerModel = ReaderModel(sessionModel: sessionModel)
  }

  func start() {
    if sessionModel.session == nil {
      showLogin()
    } else {
      showFeeds()
    }
  }

  func resumeTokenRenewal() {
    sessionModel.resumeTokenRenewal()
  }

  /// ログイン画面の表示
  private func showLogin() {
    let controller = LoginController(sessionModel: sessionModel)
    controller.login = { [weak self] serverURL, secret in
      Task { @MainActor [weak self] in
        await self?.login(serverURL: serverURL, secret: secret)
      }
    }
    let navigation = UINavigationController(rootViewController: controller)
    self.navigation = navigation
    window.rootViewController = navigation
  }

  /// フィード一覧画面を表示する
  private func showFeeds() {
    let controller = FeedScreenController(
      readerModel: readerModel, sessionModel: sessionModel,
      select: { [weak self] in self?.showArticles($0) },
      openSettings: { [weak self] in self?.showSettings() })
    let navigation = UINavigationController(rootViewController: controller)
    self.navigation = navigation
    window.rootViewController = navigation
  }

  /// 記事一覧を表示する
  private func showArticles(_ scope: ArticleScope) {
    let controller = ArticleListController(model: readerModel, scope: scope) { [weak self] id in
      self?.showArticle(id)
    }
    navigation?.pushViewController(controller, animated: true)
  }

  /// 記事詳細を表示する
  private func showArticle(_ id: Int) {
    let controller = ArticleDetailController(model: readerModel, articleID: id)
    navigation?.pushViewController(controller, animated: true)
  }

  /// 設定を表示する
  private func showSettings() {
    let controller = SettingsController(
      readerModel: readerModel, sessionModel: sessionModel,
      logout: { [weak self] in self?.logout() })
    navigation?.pushViewController(controller, animated: true)
  }

  /// ログインを実行する
  private func login(serverURL: String, secret: String) async {
    guard let session = await sessionModel.authenticate(serverURL: serverURL, secret: secret) else {
      return
    }
    do {
      try readerModel.clear()
      try sessionModel.startSession(session)
      showFeeds()
      await readerModel.refreshFeeds()
    } catch {
      sessionModel.errorMessage = error.localizedDescription
    }
  }

  /// ログアウトを実行する
  private func logout() {
    do {
      try readerModel.clear()
      try sessionModel.logout()
      showLogin()
    } catch {
      sessionModel.errorMessage = error.localizedDescription
    }
  }
}
