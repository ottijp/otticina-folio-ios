import UIKit

final class CircleView: UIView {
  var diameter: CGFloat {
    didSet { invalidateIntrinsicContentSize() }
  }

  init(diameter: CGFloat, color: UIColor) {
    self.diameter = diameter
    super.init(frame: .zero)
    backgroundColor = color
    setContentHuggingPriority(.required, for: .horizontal)
    setContentHuggingPriority(.required, for: .vertical)
    setContentCompressionResistancePriority(.required, for: .horizontal)
    setContentCompressionResistancePriority(.required, for: .vertical)
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  override var intrinsicContentSize: CGSize {
    CGSize(width: diameter, height: diameter)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    layer.cornerRadius = min(bounds.width, bounds.height) / 2
  }
}
