import SwiftUI

struct ContentView: View {
  @StateObject private var sessionModel: SessionModel
  @StateObject private var readerModel: ReaderModel
  @Environment(\.scenePhase) private var scenePhase

  init() {
    let sessionModel = SessionModel()
    _sessionModel = StateObject(wrappedValue: sessionModel)
    _readerModel = StateObject(wrappedValue: ReaderModel(sessionModel: sessionModel))
  }
  var body: some View {
    NavigationStack {
      if sessionModel.session == nil {
        LoginView(
          serverURL: $sessionModel.serverURL, secret: $sessionModel.secret,
          isLoading: sessionModel.isLoading,
          errorMessage: sessionModel.errorMessage
        ) {
          Task { await login() }
        }
      } else {
        FeedListView(
          snapshot: readerModel.snapshot,
          errorMessage: readerModel.errorMessage ?? sessionModel.errorMessage,
          refresh: { await readerModel.refreshFeeds() },
          logout: logout)
      }
    }
    .environmentObject(readerModel)
    .onChange(of: scenePhase, initial: true) { _, phase in
      // アプリがアクティブになったらトークン更新タイマを再開する
      if phase == .active { sessionModel.resumeTokenRenewal() }
    }
  }

  private func login() async {
    guard let session = await sessionModel.authenticate() else { return }
    do {
      try readerModel.clear()
      try sessionModel.startSession(session)
      await readerModel.refreshFeeds()
    } catch {
      sessionModel.errorMessage = error.localizedDescription
    }
  }

  private func logout() {
    do {
      try readerModel.clear()
      try sessionModel.logout()
    } catch {
      sessionModel.errorMessage = error.localizedDescription
    }
  }
}

#Preview {
  ContentView()
}
