import SwiftUI

enum FolioStyle {
  static let accent = Color.accentColor
  static let danger = Color.red
  struct Spacing {
    // swiftlint:disable identifier_name
    static let xs2: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 16
    // swiftlint:enable identifier_name
  }
  struct Size {
    static let xs2: CGFloat = 8
  }
  static let listRowVerticalInsets: CGFloat = 14
}
