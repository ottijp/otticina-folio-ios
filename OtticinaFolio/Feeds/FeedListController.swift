import Combine
import UIKit

final class FeedListController: UITableViewController {
  nonisolated enum Section: Hashable, Sendable {
    case error, empty, all, categories, feeds
  }

  nonisolated enum Row: Hashable, Sendable {
    case error, empty, all
    case category(Int)
    case feed(Int)
  }

  private struct Entry: Equatable {
    let title: String
    let count: Int
    let symbol: String
  }

  private let readerModel: ReaderModel
  private let sessionModel: SessionModel?
  private let select: (ArticleScope) -> Void
  private var dataSource: FeedDataSource!
  private var subscriptions = Set<AnyCancellable>()
  private var entries: [Row: Entry] = [:]
  private var displayedError: String?
  private var hasAppliedSnapshot = false

  init(
    readerModel: ReaderModel, sessionModel: SessionModel?,
    select: @escaping (ArticleScope) -> Void
  ) {
    self.readerModel = readerModel
    self.sessionModel = sessionModel
    self.select = select
    super.init(style: .grouped)
    title = String(localized: "Feeds")
    navigationItem.largeTitleDisplayMode = .never
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    configureViews()
    configureDataSource()
    updateContent()

    // モデルの変更を監視する
    readerModel.objectWillChange
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in self?.updateContent() }
      }
      .store(in: &subscriptions)
    sessionModel?.objectWillChange
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in self?.updateContent() }
      }
      .store(in: &subscriptions)
  }

  private func configureViews() {
    tableView.register(FeedCell.self, forCellReuseIdentifier: "feed")

    // 更新コントローラ
    let refreshControl = UIRefreshControl()
    refreshControl.addTarget(self, action: #selector(refreshRequested), for: .valueChanged)
    self.refreshControl = refreshControl
  }

  private func configureDataSource() {
    dataSource = FeedDataSource(tableView: tableView) { [weak self] tableView, indexPath, row in
      guard let self else { return nil }
      switch row {
      case .error:
        // エラー表示
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.backgroundConfiguration = .clear()
        var content = cell.defaultContentConfiguration()
        content.text = self.displayedError
        content.textProperties.font = .preferredFont(forTextStyle: .footnote)
        content.textProperties.color = FolioStyle.danger
        content.textProperties.numberOfLines = 0
        cell.contentConfiguration = content
        cell.selectionStyle = .none
        return cell
      case .empty:
        // フィード無し表示
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        var content = cell.defaultContentConfiguration()
        content.text = String(localized: "No feeds")
        content.secondaryText = String(localized: "Pull down to sync.")
        content.image = UIImage(systemName: "tray")
        cell.contentConfiguration = content
        cell.selectionStyle = .none
        return cell
      case .all, .category, .feed:
        // すべて，カテゴリ，フィード表示
        guard let entry = self.entries[row],
          let cell = tableView.dequeueReusableCell(withIdentifier: "feed", for: indexPath)
            as? FeedCell
        else { return nil }
        cell.configure(title: entry.title, symbol: entry.symbol, unreadCount: entry.count)
        return cell
      }
    }
  }

  /// 表示内容の更新
  private func updateContent() {
    let previousEntries = entries
    let previousError = displayedError
    displayedError = readerModel.errorMessage ?? sessionModel?.errorMessage
    var newEntries: [Row: Entry] = [:]
    var snapshot = NSDiffableDataSourceSnapshot<Section, Row>()
    if displayedError != nil {
      snapshot.appendSections([.error])
      snapshot.appendItems([.error], toSection: .error)
    }
    if let feedSnapshot = readerModel.snapshot {
      appendFeedItems(feedSnapshot, to: &snapshot, entries: &newEntries)
    } else {
      snapshot.appendSections([.empty])
      snapshot.appendItems([.empty], toSection: .empty)
    }
    entries = newEntries

    // データソースの差分を計算して適用する
    let previous = dataSource.snapshot()
    let existing = Set(previous.itemIdentifiers)
    let changed = snapshot.itemIdentifiers.filter { row in
      guard existing.contains(row) else { return false }
      if row == .error { return previousError != displayedError }
      return previousEntries[row] != entries[row]
    }
    snapshot.reconfigureItems(changed)
    let structureChanged =
      previous.sectionIdentifiers != snapshot.sectionIdentifiers
      || previous.itemIdentifiers != snapshot.itemIdentifiers
    if structureChanged || !changed.isEmpty {
      dataSource.apply(snapshot, animatingDifferences: hasAppliedSnapshot && structureChanged)
      hasAppliedSnapshot = true
    }
  }

  /// フィードアイテムをデータソーススナップショットに追加する
  private func appendFeedItems(
    _ feedSnapshot: FeedSnapshot,
    to snapshot: inout NSDiffableDataSourceSnapshot<Section, Row>,
    entries: inout [Row: Entry]
  ) {
    // セクションの追加
    snapshot.appendSections([.all, .categories, .feeds])

    // Allアイテムの追加
    entries[.all] = Entry(
      title: String(localized: "All"), count: feedSnapshot.unreadCount, symbol: "tray.full")
    snapshot.appendItems([.all], toSection: .all)

    // カテゴリアイテムの追加
    for category in feedSnapshot.categories where 0 < category.unreadCount {
      guard let id = Int(category.id) else { continue }
      let row = Row.category(id)
      entries[row] = Entry(title: category.title, count: category.unreadCount, symbol: "folder")
      snapshot.appendItems([row], toSection: .categories)
    }

    // フィードアイテムの追加
    for feed in feedSnapshot.feeds where 0 < feed.unreadCount {
      guard let id = Int(feed.id) else { continue }
      let row = Row.feed(id)
      entries[row] = Entry(
        title: feed.title, count: feed.unreadCount, symbol: "dot.radiowaves.left.and.right")
      snapshot.appendItems([row], toSection: .feeds)
    }
  }

  /// 引っ張って更新
  @objc private func refreshRequested() {
    Task { [weak self] in
      guard let self else { return }
      await readerModel.refreshFeeds()
      refreshControl?.endRefreshing()
    }
  }

  override func tableView(
    _ tableView: UITableView, willSelectRowAt indexPath: IndexPath
  ) -> IndexPath? {
    guard let row = dataSource.itemIdentifier(for: indexPath) else { return nil }
    switch row {
    case .error, .empty: return nil
    case .all, .category, .feed: return indexPath
    }
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    guard let row = dataSource.itemIdentifier(for: indexPath) else { return }
    switch row {
    case .all:
      select(.all)
    case .category(let id):
      if let entry = entries[row] { select(.category(id: id, title: entry.title)) }
    case .feed(let id):
      if let entry = entries[row] { select(.feed(id: id, title: entry.title)) }
    case .error, .empty:
      break
    }
  }

  private final class FeedDataSource: UITableViewDiffableDataSource<Section, Row> {
    override func tableView(
      _ tableView: UITableView, titleForHeaderInSection section: Int
    ) -> String? {
      switch snapshot().sectionIdentifiers[section] {
      case .categories: return String(localized: "Categories")
      case .feeds: return String(localized: "Feeds")
      case .error, .empty, .all: return nil
      }
    }
  }
}
