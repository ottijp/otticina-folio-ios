import Combine
import UIKit

private final class LoginScrollView: UIScrollView {
  override func touchesShouldCancel(in view: UIView) -> Bool {
    var candidate: UIView? = view
    while let current = candidate, current !== self {
      if current is UIControl { return true }
      candidate = current.superview
    }
    return super.touchesShouldCancel(in: view)
  }
}

final class LoginController: UIViewController {
  private let scrollView = LoginScrollView()
  private let stack = UIStackView()
  private let serverField = UITextField()
  private let secretField = UITextField()
  private let loginButton = UIButton(type: .system)
  private let errorLabel = UILabel()
  private var subscriptions = Set<AnyCancellable>()
  private var isLoading = false
  private var lastScrollViewSize = CGSize.zero
  var login: (String, String) -> Void = { _, _ in }

  init(sessionModel: SessionModel) {
    super.init(nibName: nil, bundle: nil)
    serverField.text = sessionModel.serverURL
    update(isLoading: sessionModel.isLoading, errorMessage: sessionModel.errorMessage)

    // セッションエラーを監視する
    sessionModel.$isLoading.combineLatest(sessionModel.$errorMessage)
      .receive(on: DispatchQueue.main)
      .sink { [weak self] isLoading, errorMessage in
        Task { @MainActor [weak self] in
          self?.update(isLoading: isLoading, errorMessage: errorMessage)
        }
      }
      .store(in: &subscriptions)
  }

  #if DEBUG
    init(previewServerURL: String) {
      super.init(nibName: nil, bundle: nil)
      serverField.text = previewServerURL
    }
  #endif

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemGroupedBackground
    configureFields()
    configureButton()
    configureLayout()

    updateButton()
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    // ビューサイズが変わったらアクティブなフィールドまでスクロールする
    guard lastScrollViewSize != scrollView.bounds.size else { return }
    lastScrollViewSize = scrollView.bounds.size
    scrollToActiveField()
  }

  private func scrollToActiveField() {
    let activeField = serverField.isFirstResponder ? serverField : secretField
    if activeField.isFirstResponder {
      let rect = activeField.convert(activeField.bounds, to: scrollView)
      scrollView.scrollRectToVisible(
        rect.insetBy(dx: 0, dy: -FolioStyle.Spacing.sm), animated: false)
    }
  }

  private func configureFields() {
    // フィールド共通
    for field in [serverField, secretField] {
      field.font = .preferredFont(forTextStyle: .body)
      field.adjustsFontForContentSizeCategory = true
      field.autocapitalizationType = .none
      field.autocorrectionType = .no
      field.addTarget(self, action: #selector(inputChanged), for: .editingChanged)
      field.addTarget(self, action: #selector(fieldDidBeginEditing), for: .editingDidBegin)
    }

    // Server URL
    serverField.placeholder = "https://example.com"
    serverField.accessibilityLabel = String(localized: "Server URL")
    serverField.keyboardType = .URL
    serverField.textContentType = .URL
    serverField.borderStyle = .roundedRect

    // Login secret
    secretField.accessibilityLabel = String(localized: "Login secret")
    secretField.isSecureTextEntry = true
    secretField.borderStyle = .roundedRect
  }

  private func configureButton() {
    var configuration = UIButton.Configuration.plain()
    configuration.title = String(localized: "Login")
    configuration.imagePadding = FolioStyle.Spacing.xs
    loginButton.configuration = configuration
    loginButton.addTarget(self, action: #selector(loginRequested), for: .touchUpInside)
  }

  private func configureLayout() {
    // 全体スクロール
    scrollView.keyboardDismissMode = .onDrag
    scrollView.alwaysBounceVertical = true
    scrollView.delaysContentTouches = false
    scrollView.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(scrollView)

    // 全体スタック
    stack.axis = .vertical
    stack.spacing = FolioStyle.Spacing.sm
    stack.translatesAutoresizingMaskIntoConstraints = false
    scrollView.addSubview(stack)

    // 要素を引き伸ばさず，収まらない場合はスクロール領域を広げる．
    let contentHeight = scrollView.contentLayoutGuide.heightAnchor.constraint(
      equalTo: scrollView.frameLayoutGuide.heightAnchor)
    contentHeight.priority = UILayoutPriority(rawValue: UILayoutPriority.defaultLow.rawValue - 1)
    NSLayoutConstraint.activate([
      scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      scrollView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
      scrollView.contentLayoutGuide.heightAnchor.constraint(
        greaterThanOrEqualTo: scrollView.frameLayoutGuide.heightAnchor),
      contentHeight,
      stack.centerYAnchor.constraint(equalTo: scrollView.contentLayoutGuide.centerYAnchor),
      stack.topAnchor.constraint(
        greaterThanOrEqualTo: scrollView.contentLayoutGuide.topAnchor,
        constant: FolioStyle.Spacing.sm),
      stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
      stack.bottomAnchor.constraint(
        lessThanOrEqualTo: scrollView.contentLayoutGuide.bottomAnchor,
        constant: -FolioStyle.Spacing.sm),
      scrollView.contentLayoutGuide.widthAnchor.constraint(
        equalTo: scrollView.frameLayoutGuide.widthAnchor),
    ])

    // タイトル
    let title = UILabel()
    title.text = "Otticina Folio"
    title.font = .preferredFont(forTextStyle: .largeTitle)
    title.adjustsFontForContentSizeCategory = true
    title.numberOfLines = 0
    stack.addArrangedSubview(title)
    stack.setCustomSpacing(FolioStyle.Spacing.lg, after: title)

    // Server URL
    stack.addArrangedSubview(formField(title: String(localized: "Server URL"), field: serverField))

    // Login secret
    stack.addArrangedSubview(
      formField(title: String(localized: "Login secret"), field: secretField))

    // エラーメッセージ
    errorLabel.font = .preferredFont(forTextStyle: .footnote)
    errorLabel.adjustsFontForContentSizeCategory = true
    errorLabel.textColor = FolioStyle.danger
    errorLabel.numberOfLines = 0
    errorLabel.isHidden = errorLabel.text == nil
    stack.addArrangedSubview(errorLabel)

    // ログインボタン
    stack.addArrangedSubview(loginButton)
  }

  private func formField(title: String, field: UITextField) -> UIStackView {
    let heading = UILabel()
    heading.text = title
    heading.font = .preferredFont(forTextStyle: .footnote)
    heading.adjustsFontForContentSizeCategory = true
    heading.textColor = .secondaryLabel
    heading.numberOfLines = 0
    let fieldStack = UIStackView(arrangedSubviews: [heading, field])
    fieldStack.axis = .vertical
    fieldStack.spacing = FolioStyle.Spacing.xs
    return fieldStack
  }

  func update(isLoading: Bool, errorMessage: String?) {
    self.isLoading = isLoading
    errorLabel.text = errorMessage
    errorLabel.isHidden = errorMessage == nil
    if isViewLoaded { updateButton() }
  }

  private func updateButton() {
    loginButton.isEnabled =
      !isLoading && !(serverField.text ?? "").isEmpty && !(secretField.text ?? "").isEmpty
    loginButton.configuration?.showsActivityIndicator = isLoading
  }

  @objc private func inputChanged() { updateButton() }

  @objc private func fieldDidBeginEditing() { scrollToActiveField() }

  @objc private func loginRequested() {
    view.endEditing(true)
    login(serverField.text ?? "", secretField.text ?? "")
  }
}

#if DEBUG
  #Preview("ログイン") {
    UINavigationController(rootViewController: LoginController(previewServerURL: ""))
  }

  #Preview("ローディング") {
    let controller = LoginController(previewServerURL: "https://example.com")
    controller.update(isLoading: true, errorMessage: nil)
    return UINavigationController(rootViewController: controller)
  }

  #Preview("エラー") {
    let controller = LoginController(previewServerURL: "https://example.com")
    controller.update(isLoading: false, errorMessage: "Unable to communicate with the server.")
    return UINavigationController(rootViewController: controller)
  }
#endif
