import Combine
import UIKit

final class SettingsController: UITableViewController {
  private var errorMessage: String?
  private let logout: () -> Void
  private var subscriptions = Set<AnyCancellable>()

  init(errorMessage: String? = nil, logout: @escaping () -> Void) {
    self.errorMessage = errorMessage
    self.logout = logout
    super.init(style: .insetGrouped)
    title = String(localized: "Settings")
    navigationItem.largeTitleDisplayMode = .never
  }

  convenience init(
    readerModel: ReaderModel, sessionModel: SessionModel, logout: @escaping () -> Void
  ) {
    self.init(errorMessage: readerModel.errorMessage ?? sessionModel.errorMessage, logout: logout)

    // セッションエラーを監視
    readerModel.$errorMessage.combineLatest(sessionModel.$errorMessage)
      .receive(on: DispatchQueue.main)
      .sink { [weak self] readerError, sessionError in
        Task { @MainActor [weak self] in
          self?.updateError(readerError ?? sessionError)
        }
      }
      .store(in: &subscriptions)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func updateError(_ message: String?) {
    guard errorMessage != message else { return }
    errorMessage = message
    if isViewLoaded { tableView.reloadData() }
  }

  override func numberOfSections(in tableView: UITableView) -> Int { errorMessage == nil ? 1 : 2 }

  override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 1 }

  override func tableView(
    _ tableView: UITableView, cellForRowAt indexPath: IndexPath
  ) -> UITableViewCell {
    let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
    var content = cell.defaultContentConfiguration()
    if errorMessage != nil && indexPath.section == 0 {
      content.text = errorMessage
      content.textProperties.font = .preferredFont(forTextStyle: .footnote)
      content.textProperties.numberOfLines = 0
      content.textProperties.color = FolioStyle.danger
      cell.selectionStyle = .none
      cell.backgroundColor = .clear
    } else {
      content.text = String(localized: "Logout")
      content.textProperties.color = FolioStyle.danger
      cell.accessibilityTraits.insert(.button)
    }
    cell.contentConfiguration = content
    return cell
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    guard errorMessage == nil || indexPath.section != 0 else { return }
    tableView.deselectRow(at: indexPath, animated: true)
    logout()
  }
}

#if DEBUG
  #Preview("設定") {
    UINavigationController(rootViewController: SettingsController(logout: {}))
  }

  #Preview("設定・エラー") {
    UINavigationController(
      rootViewController: SettingsController(
        errorMessage: "Unable to communicate with the server.", logout: {}))
  }
#endif
