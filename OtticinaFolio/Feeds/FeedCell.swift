import CoreText
import UIKit

final class FeedCell: UITableViewCell {
  private let symbolView = UIImageView()
  private let nameLabel = UILabel()
  private let countLabel = UILabel()

  override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
    super.init(style: style, reuseIdentifier: reuseIdentifier)
    accessoryType = .disclosureIndicator

    // アイコン
    symbolView.contentMode = .scaleAspectFit
    symbolView.tintColor = .tintColor
    symbolView.setContentHuggingPriority(.required, for: .horizontal)
    symbolView.widthAnchor.constraint(equalToConstant: 20).isActive = true

    // タイトル
    nameLabel.font = .preferredFont(forTextStyle: .subheadline)
    nameLabel.adjustsFontForContentSizeCategory = true
    nameLabel.numberOfLines = 1
    nameLabel.lineBreakMode = .byTruncatingTail

    // 未読数
    let numberSpacing: [UIFontDescriptor.FeatureKey: Int] = [
      .type: kNumberSpacingType,
      .selector: kMonospacedNumbersSelector,
    ]
    let descriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .subheadline)
      .addingAttributes([.featureSettings: [numberSpacing]])
    countLabel.font = UIFont(descriptor: descriptor, size: 0)
    countLabel.adjustsFontForContentSizeCategory = true
    countLabel.textColor = .secondaryLabel
    countLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

    // セルコンテンツ
    let stack = UIStackView(arrangedSubviews: [symbolView, nameLabel, UIView(), countLabel])
    stack.axis = .horizontal
    stack.alignment = .center
    stack.spacing = FolioStyle.Spacing.sm
    stack.translatesAutoresizingMaskIntoConstraints = false
    contentView.addSubview(stack)

    // レイアウト制約
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: FolioStyle.Spacing.xs),
      stack.bottomAnchor.constraint(
        equalTo: contentView.bottomAnchor, constant: -FolioStyle.Spacing.xs),
      stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
      contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
    ])

    isAccessibilityElement = true
    accessibilityTraits = .button
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func configure(title: String, symbol: String, unreadCount: Int) {
    symbolView.image = UIImage(systemName: symbol)
    nameLabel.text = title
    countLabel.text = unreadCount.formatted()
    accessibilityLabel = title
    accessibilityValue = String(localized: "Unread count \(unreadCount)")
  }
}
