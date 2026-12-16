import SwiftUI
import UIKit

// confirmationDialogでは確認後のアクション開始までに目立つ遅延があるため，UIAlertControllerを使う．
struct MarkAllReadConfirmation: UIViewControllerRepresentable {
  @Binding var isPresented: Bool
  let confirm: () -> Void

  func makeUIViewController(context: Context) -> UIViewController {
    UIViewController()
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(isPresented: $isPresented, confirm: confirm)
  }

  func updateUIViewController(_ controller: UIViewController, context: Context) {
    context.coordinator.isPresented = $isPresented
    context.coordinator.confirm = confirm
    guard isPresented, controller.presentedViewController == nil else { return }
    DispatchQueue.main.async {
      guard context.coordinator.isPresented.wrappedValue,
        controller.viewIfLoaded?.window != nil,
        controller.presentedViewController == nil
      else { return }

      let sheet = UIAlertController(
        title: "すべての記事を既読にしますか？", message: nil, preferredStyle: .actionSheet)
      sheet.addAction(
        UIAlertAction(title: "すべて既読にする", style: .default) { _ in
          context.coordinator.isPresented.wrappedValue = false
          context.coordinator.confirm()
        })
      sheet.addAction(
        UIAlertAction(title: String(localized: "Cancel"), style: .cancel) { _ in
          context.coordinator.isPresented.wrappedValue = false
        })
      if let popover = sheet.popoverPresentationController {
        popover.sourceView = controller.view
        popover.sourceRect = CGRect(
          x: controller.view.bounds.midX, y: controller.view.bounds.maxY, width: 1, height: 1)
        popover.permittedArrowDirections = []
      }
      controller.present(sheet, animated: true)
      sheet.presentationController?.delegate = context.coordinator
    }
  }

  final class Coordinator: NSObject, UIAdaptivePresentationControllerDelegate {
    var isPresented: Binding<Bool>
    var confirm: () -> Void

    init(isPresented: Binding<Bool>, confirm: @escaping () -> Void) {
      self.isPresented = isPresented
      self.confirm = confirm
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
      isPresented.wrappedValue = false
    }
  }
}
