import UIKit

final class ArticleCell: UITableViewCell {
  private let unreadMark = CircleView(
    diameter: FolioStyle.Size.xs2, color: .tintColor)
  private let feedLabel = UILabel()
  private let dateLabel = UILabel()
  private let titleLabel = UILabel()
  private let excerptLabel = UILabel()
  private let stack = UIStackView()

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    configureViews()
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  private func configureViews() {
    accessoryType = .disclosureIndicator
    selectionStyle = .default
    isAccessibilityElement = true
    accessibilityTraits = .button

    // header
    feedLabel.font = .preferredFont(forTextStyle: .caption1)
    feedLabel.adjustsFontForContentSizeCategory = true
    feedLabel.textColor = .secondaryLabel
    feedLabel.lineBreakMode = .byTruncatingTail
    dateLabel.font = .preferredFont(forTextStyle: .caption1)
    dateLabel.adjustsFontForContentSizeCategory = true
    dateLabel.textColor = .secondaryLabel
    dateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
    let header = UIStackView(arrangedSubviews: [unreadMark, feedLabel, UIView(), dateLabel])
    header.axis = .horizontal
    header.alignment = .center
    header.spacing = FolioStyle.Spacing.xs

    // title and excerpt
    titleLabel.font = .preferredFont(forTextStyle: .subheadline)
    titleLabel.adjustsFontForContentSizeCategory = true
    titleLabel.numberOfLines = 2
    titleLabel.lineBreakMode = .byTruncatingTail
    titleLabel.setContentCompressionResistancePriority(.required, for: .vertical)
    excerptLabel.font = .preferredFont(forTextStyle: .footnote)
    excerptLabel.adjustsFontForContentSizeCategory = true
    excerptLabel.textColor = .secondaryLabel
    excerptLabel.numberOfLines = 2
    excerptLabel.lineBreakMode = .byTruncatingTail
    stack.axis = .vertical
    stack.spacing = FolioStyle.Spacing.xs2
    stack.addArrangedSubview(header)
    stack.addArrangedSubview(titleLabel)
    stack.addArrangedSubview(excerptLabel)
    stack.addArrangedSubview(UIView())
    stack.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(stack)

    // constraint
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: FolioStyle.Spacing.xs),
      stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
      stack.bottomAnchor.constraint(
        equalTo: contentView.bottomAnchor, constant: -FolioStyle.Spacing.xs),
    ])
  }

  func configure(_ article: Article) {
    unreadMark.alpha = article.isRead ? 0 : 1
    feedLabel.text = article.feedTitle
    dateLabel.text = article.publicationDate?.formatted(date: .abbreviated, time: .omitted)
    titleLabel.text = article.title
    excerptLabel.numberOfLines = 2
    excerptLabel.text = article.plainText
    accessibilityLabel = [article.feedTitle, article.title, dateLabel.text, article.plainText]
      .compactMap { $0 }.joined(separator: ", ")
    accessibilityValue = article.isRead ? String(localized: "Read") : String(localized: "Unread")
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    // タイトルが2行なら要約は1行，タイトルが1行なら要約は2行にする
    guard 0 < titleLabel.bounds.width else { return }
    let singleLineHeight = titleLabel.font.lineHeight
    let measuredHeight = titleLabel.sizeThatFits(
      CGSize(width: titleLabel.bounds.width, height: .greatestFiniteMagnitude)
    ).height
    let numberOfLines = singleLineHeight * 1.5 < measuredHeight ? 1 : 2
    if excerptLabel.numberOfLines != numberOfLines {
      excerptLabel.numberOfLines = numberOfLines
    }
  }
}
