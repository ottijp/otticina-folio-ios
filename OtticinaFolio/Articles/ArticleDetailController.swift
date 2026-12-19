import Combine
import UIKit
import WebKit

final class ArticleDetailController: UIViewController, WKNavigationDelegate {
  enum LoadState {
    /// フィードのHTMLをレンダリングしている状態
    case normal
    /// フィードのHTMLがレンダリングできずタグを除いたテキストでレンダリングしている状態
    case fallback
    /// fallbackもレンダリングできない状態
    case failed
  }

  private let model: ReaderModel
  private let articleID: Int
  private var subscriptions = Set<AnyCancellable>()
  private var readButton: UIBarButtonItem!
  private var shareButton: UIBarButtonItem!
  private var webView: WKWebView!
  private var loadState: LoadState
  private var currentNavigation: WKNavigation?
  private var lastHTML: String?
  private var lastBaseURL: URL?
  private var didMarkRead = false

  init(model: ReaderModel, articleID: Int, initialState: LoadState = .normal) {
    self.model = model
    self.articleID = articleID
    loadState = initialState
    super.init(nibName: nil, bundle: nil)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    configureWebView()
    navigationItem.largeTitleDisplayMode = .never
    readButton = UIBarButtonItem(
      image: nil, style: .plain, target: self, action: #selector(toggleRead))
    shareButton = UIBarButtonItem(
      barButtonSystemItem: .action, target: self, action: #selector(shareArticle))
    updateContent()

    // モデルの変更を監視
    model.objectWillChange
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in self?.modelDidChange() }
      }
      .store(in: &subscriptions)
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    // 記事を開いた時に既読にする
    markReadIfNeeded()
  }

  private func configureWebView() {
    let configuration = WKWebViewConfiguration()
    configuration.defaultWebpagePreferences.allowsContentJavaScript = false
    webView = WKWebView(frame: .zero, configuration: configuration)
    webView.isOpaque = false
    webView.backgroundColor = .systemBackground
    webView.scrollView.backgroundColor = .systemBackground
    webView.underPageBackgroundColor = .systemBackground
    webView.navigationDelegate = self
    webView.scrollView.alwaysBounceHorizontal = false
    webView.scrollView.contentInsetAdjustmentBehavior = .automatic
    webView.translatesAutoresizingMaskIntoConstraints = false
    view.backgroundColor = .systemBackground
    view.addSubview(webView)
    NSLayoutConstraint.activate([
      webView.topAnchor.constraint(equalTo: view.topAnchor),
      webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
    ])
  }

  /// 表示対象の記事
  private var article: Article? {
    model.articleCache.articles.first { $0.id == articleID }
  }

  private func modelDidChange() {
    markReadIfNeeded()
    updateContent()
  }

  private func markReadIfNeeded() {
    // この画面で未読に戻した時に既読に戻らないようにdidMarkReadを見る
    guard !didMarkRead, !model.isSyncing, let article else { return }
    didMarkRead = true
    if !article.isRead { model.setRead(true, ids: [article.id]) }
  }

  private func updateContent() {
    guard let article else {
      navigationItem.rightBarButtonItems = []
      showUnavailable(String(localized: "Article not found"))
      return
    }
    updateButtons(for: article)
    guard loadState != .failed else {
      showUnavailable(String(localized: "Unable to display article content."))
      return
    }

    // 記事の内容をwebviewにレンダリングする
    contentUnavailableConfiguration = nil
    webView.isHidden = false
    let document = ArticleHTML.make(article: article, fallback: loadState == .fallback)
    guard document != lastHTML || article.url != lastBaseURL else { return }
    lastHTML = document
    lastBaseURL = article.url
    currentNavigation = webView.loadHTMLString(document, baseURL: article.url)
  }

  /// 対象のコンテンツが利用できない旨を表示する
  private func showUnavailable(_ message: String) {
    webView.isHidden = true
    var configuration = UIContentUnavailableConfiguration.empty()
    configuration.image = UIImage(systemName: "doc.text")
    configuration.text = message
    contentUnavailableConfiguration = configuration
  }

  /// ツールバーのボタンを更新
  private func updateButtons(for article: Article) {
    readButton.image = UIImage(systemName: article.isRead ? "circlebadge" : "circlebadge.fill")
    readButton.accessibilityLabel = String(localized: article.isRead ? "Make unread" : "Make read")
    readButton.tintColor = article.isRead ? nil : .tintColor
    readButton.isEnabled = !model.isSyncing
    if let url = article.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
      navigationItem.rightBarButtonItems = [shareButton, readButton]
    } else {
      navigationItem.rightBarButtonItems = [readButton]
    }
  }

  /// 既読・未読を切り替える
  @objc private func toggleRead() {
    guard let article, !model.isSyncing else { return }
    model.setRead(!article.isRead, ids: [article.id])
  }

  /// 記事をシェアする
  @objc private func shareArticle() {
    guard let url = article?.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
      return
    }
    let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
    activity.popoverPresentationController?.barButtonItem = shareButton
    present(activity, animated: true)
  }

  func webView(
    _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    // loadHTMLStringによる読み込みなどを許可する
    guard action.navigationType == .linkActivated else {
      decisionHandler(.allow)
      return
    }
    // a リンクは標準ブラウザで開く
    if let url = action.request.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
      UIApplication.shared.open(url)
    }
    // http, https以外は拒否する
    decisionHandler(.cancel)
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    handleFailure(navigation, error: error)
  }

  func webView(
    _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: Error
  ) {
    handleFailure(navigation, error: error)
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    advanceFailureState()
  }

  /// webviewのナビゲーションエラーをハンドルする
  private func handleFailure(_ navigation: WKNavigation?, error: Error) {
    guard let navigation, navigation === currentNavigation,
      (error as NSError).code != NSURLErrorCancelled
    else { return }
    advanceFailureState()
  }

  /// レンダリングの読み込みエラー状態にする
  private func advanceFailureState() {
    guard loadState != .failed else { return }
    loadState = loadState == .normal ? .fallback : .failed
    updateContent()
  }
}
