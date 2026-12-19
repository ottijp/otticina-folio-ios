import Combine
import UIKit

final class ArticleListController: UITableViewController {
  nonisolated enum Row: Hashable, Sendable {
    case error
    case article(Int)
  }

  private let model: ReaderModel
  private let scope: ArticleScope
  var select: (Int) -> Void
  private let emptyLabel = UILabel()
  private var markAllButton: UIBarButtonItem!
  private var dataSource: UITableViewDiffableDataSource<Int, Row>!
  private var subscriptions = Set<AnyCancellable>()
  // 既読になっても記事一覧を表示している間は表示し続けるためのIDセット
  private var visibleArticleIDs = Set<Int>()
  private var articlesByID: [Int: Article] = [:]
  private var orderedArticleIDs: [Int] = []
  private var displayedError: String?
  private var hasAppliedSnapshot = false

  init(model: ReaderModel, scope: ArticleScope, select: @escaping (Int) -> Void) {
    self.model = model
    self.scope = scope
    self.select = select
    super.init(style: .plain)
    title = scope.title
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    configureViews()
    configureDataSource()
    addUnreadArticles()
    updateContent()
    // dynamic typeの変更を監視して行高を変える
    let sizeCategory = UITraitPreferredContentSizeCategory.self
    registerForTraitChanges([sizeCategory]) { (controller: Self, _: UITraitCollection) in
      controller.tableView.beginUpdates()
      controller.tableView.endUpdates()
    }
    // モデルの変更を監視して差分を適用する
    model.objectWillChange
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in self?.modelDidChange() }
      }
      .store(in: &subscriptions)
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    navigationController?.setToolbarHidden(false, animated: animated)
  }

  override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    navigationController?.setToolbarHidden(true, animated: animated)
  }

  private func configureViews() {
    view.backgroundColor = .systemBackground
    tableView.delegate = self
    tableView.register(ArticleCell.self, forCellReuseIdentifier: "article")

    // refresh controller
    let refreshControl = UIRefreshControl()
    refreshControl.addTarget(self, action: #selector(refreshRequested), for: .valueChanged)
    self.refreshControl = refreshControl

    // toolbar
    let markAllTitle = String(localized: "Mark All as Read")
    let markAllImage = UIImage(systemName: "checkmark")
    let markAllAction = UIAction(title: markAllTitle, image: markAllImage) { [weak self] _ in
      self?.confirmMarkAllRead()
    }
    markAllButton = UIBarButtonItem(
      title: markAllTitle, image: markAllImage, primaryAction: markAllAction, menu: nil)
    toolbarItems = [.flexibleSpace(), markAllButton, .flexibleSpace()]

    // no articles label
    emptyLabel.text =
      String(localized: "No articles") + "\n" + String(localized: "Pull down to sync.")
    emptyLabel.textAlignment = .center
    emptyLabel.numberOfLines = 0
    emptyLabel.textColor = .secondaryLabel
    emptyLabel.font = .preferredFont(forTextStyle: .body)
    emptyLabel.adjustsFontForContentSizeCategory = true
  }

  private func configureDataSource() {
    let table: UITableView = tableView
    dataSource = UITableViewDiffableDataSource(tableView: table) { [weak self] view, path, row in
      guard let self else { return nil }
      switch row {
      case .error:
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        var content = cell.defaultContentConfiguration()
        content.text = self.displayedError
        content.textProperties.font = .preferredFont(forTextStyle: .footnote)
        content.textProperties.color = FolioStyle.danger
        content.textProperties.numberOfLines = 0
        cell.contentConfiguration = content
        cell.selectionStyle = .none
        return cell
      case .article(let id):
        guard let article = self.articlesByID[id],
          let cell = view.dequeueReusableCell(withIdentifier: "article", for: path)
            as? ArticleCell
        else { return nil }
        cell.configure(article)
        return cell
      }
    }
  }

  private func modelDidChange() {
    addUnreadArticles()
    updateContent()
  }

  /// 表示記事セットにない追未読記事を追加する
  private func addUnreadArticles() {
    visibleArticleIDs.formUnion(model.articles(in: scope).filter { !$0.isRead }.map(\.id))
  }

  /// 表示内容の更新
  private func updateContent() {
    let articles = model.articles(in: scope).filter { visibleArticleIDs.contains($0.id) }
    let previousArticles = articlesByID
    let previousError = displayedError
    articlesByID = Dictionary(uniqueKeysWithValues: articles.map { ($0.id, $0) })
    orderedArticleIDs = articles.map(\.id)
    displayedError = model.errorMessage
    markAllButton.isEnabled = !model.isSyncing && articles.contains { !$0.isRead }
    tableView.backgroundView = articles.isEmpty && !model.isSyncing ? emptyLabel : nil

    // データソースの差分を計算して適用する
    let previous = dataSource.snapshot()
    var snapshot = NSDiffableDataSourceSnapshot<Int, Row>()
    snapshot.appendSections([0])
    if displayedError != nil { snapshot.appendItems([.error]) }
    snapshot.appendItems(articles.map { .article($0.id) })
    let existing = Set(previous.itemIdentifiers)
    let changed = snapshot.itemIdentifiers.filter { row in
      guard existing.contains(row) else { return false }
      switch row {
      case .error:
        return previousError != displayedError
      case .article(let id):
        guard let old = previousArticles[id], let article = articlesByID[id] else { return false }
        return old.isRead != article.isRead || old.title != article.title
          || old.content != article.content || old.feedTitle != article.feedTitle
          || old.publishedAt != article.publishedAt
      }
    }
    snapshot.reconfigureItems(changed)
    let itemsChanged = previous.itemIdentifiers != snapshot.itemIdentifiers
    if itemsChanged || !changed.isEmpty {
      dataSource.apply(snapshot, animatingDifferences: hasAppliedSnapshot && itemsChanged)
      hasAppliedSnapshot = true
    }
  }

  /// 引っ張って更新
  @objc private func refreshRequested() {
    Task { [weak self] in
      guard let self else { return }
      await model.refreshFeeds()
      refreshControl?.endRefreshing()
    }
  }

  /// すべてを既読にする確認ダイアログを表示する
  private func confirmMarkAllRead() {
    let alert = UIAlertController(
      title: String(localized: "Mark all articles as read?"), message: nil,
      preferredStyle: .actionSheet)
    let title = String(localized: "Mark All as Read")
    let confirm = UIAlertAction(title: title, style: .default) { [weak self] _ in
      guard let self, !self.model.isSyncing else { return }
      self.model.setRead(true, ids: self.orderedArticleIDs)
      self.navigationController?.popViewController(animated: true)
    }
    alert.addAction(confirm)
    alert.addAction(UIAlertAction(title: String(localized: "Cancel"), style: .cancel))
    // 表示元を指定するとポップオーバーになって下部に表示できるが，確認操作後の処理にラグが生じるため，有効にしていない．
    // alert.popoverPresentationController?.barButtonItem = markAllButton
    present(alert, animated: true)
  }

  override func tableView(
    _ tableView: UITableView, heightForRowAt indexPath: IndexPath
  ) -> CGFloat {
    guard case .article? = dataSource.itemIdentifier(for: indexPath) else {
      return UITableView.automaticDimension
    }
    return UIFontMetrics(forTextStyle: .body).scaledValue(for: 100, compatibleWith: traitCollection)
  }

  override func tableView(
    _ tableView: UITableView, willSelectRowAt indexPath: IndexPath
  ) -> IndexPath? {
    guard !model.isSyncing, case .article? = dataSource.itemIdentifier(for: indexPath) else {
      return nil
    }
    return indexPath
  }

  override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
    guard case .article(let id)? = dataSource.itemIdentifier(for: indexPath) else { return }
    select(id)
  }

  /// 記事の長押しでその記事までを既読にするダイアログを表示する
  override func tableView(
    _ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath, point: CGPoint
  ) -> UIContextMenuConfiguration? {
    guard !model.isSyncing, case .article(let id)? = dataSource.itemIdentifier(for: indexPath)
    else { return nil }
    return UIContextMenuConfiguration(actionProvider: { [weak self] _ in
      let action = UIAction(title: String(localized: "Mark as Read Up to Here")) { [weak self] _ in
        guard let self, !self.model.isSyncing,
          let index = self.orderedArticleIDs.firstIndex(of: id)
        else { return }
        self.model.setRead(true, ids: Array(self.orderedArticleIDs.prefix(through: index)))
      }
      return UIMenu(children: [action])
    })
  }
}
