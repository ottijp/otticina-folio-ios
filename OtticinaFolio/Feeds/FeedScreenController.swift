import Combine
import UIKit

/// フィード一覧と画面下部の同期状態を配置する．
final class FeedScreenController: UIViewController {
  private let readerModel: ReaderModel
  private let listController: FeedListController
  private let openSettings: () -> Void
  private let statusLabel = UILabel()
  private var subscriptions = Set<AnyCancellable>()

  init(
    readerModel: ReaderModel, sessionModel: SessionModel?,
    select: @escaping (ArticleScope) -> Void, openSettings: @escaping () -> Void
  ) {
    self.readerModel = readerModel
    listController = FeedListController(
      readerModel: readerModel, sessionModel: sessionModel, select: select)
    self.openSettings = openSettings
    super.init(nibName: nil, bundle: nil)
    title = String(localized: "Feeds")
    navigationItem.largeTitleDisplayMode = .never
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemGroupedBackground

    // 設定ボタン
    navigationItem.rightBarButtonItem = UIBarButtonItem(
      image: UIImage(systemName: "gearshape"), style: .plain, target: self,
      action: #selector(settingsRequested))

    // 最終同期日時のラベル
    statusLabel.font = .preferredFont(forTextStyle: .footnote)
    statusLabel.adjustsFontForContentSizeCategory = true
    statusLabel.textColor = .secondaryLabel
    statusLabel.textAlignment = .center
    statusLabel.numberOfLines = 1
    statusLabel.lineBreakMode = .byTruncatingTail
    statusLabel.translatesAutoresizingMaskIntoConstraints = false
    let statusBackground = UIView()
    statusBackground.backgroundColor = .systemGroupedBackground
    statusBackground.isUserInteractionEnabled = false
    statusBackground.translatesAutoresizingMaskIntoConstraints = false

    // フィード一覧
    addChild(listController)
    let listView = listController.view!
    listView.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(listView)
    view.addSubview(statusBackground)
    statusBackground.addSubview(statusLabel)

    // レイアウト制約
    NSLayoutConstraint.activate([
      listView.topAnchor.constraint(equalTo: view.topAnchor),
      listView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      listView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      listView.bottomAnchor.constraint(equalTo: statusBackground.topAnchor),
      statusBackground.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      statusBackground.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      statusBackground.bottomAnchor.constraint(equalTo: view.bottomAnchor),
      statusLabel.topAnchor.constraint(
        equalTo: statusBackground.topAnchor, constant: FolioStyle.Spacing.xs),
      statusLabel.leadingAnchor.constraint(
        equalTo: statusBackground.layoutMarginsGuide.leadingAnchor),
      statusLabel.trailingAnchor.constraint(
        equalTo: statusBackground.layoutMarginsGuide.trailingAnchor),
      statusLabel.bottomAnchor.constraint(
        equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -FolioStyle.Spacing.xs),
    ])

    listController.didMove(toParent: self)
    updateSyncLabel()

    // フィードの更新を監視
    readerModel.$snapshot
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in self?.updateSyncLabel() }
      }
      .store(in: &subscriptions)
  }

  private func updateSyncLabel() {
    if let syncedAt = readerModel.snapshot?.syncedAt {
      let date = syncedAt.formatted(date: .abbreviated, time: .shortened)
      statusLabel.text = String(localized: "Last sync: \(date)")
    } else {
      statusLabel.text = String(localized: "Not synced")
    }
  }

  @objc private func settingsRequested() { openSettings() }
}
