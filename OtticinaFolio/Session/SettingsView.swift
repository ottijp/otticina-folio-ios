import SwiftUI

struct SettingsView: View {
  let errorMessage: String?
  let logout: () -> Void

  var body: some View {
    Form {
      if let errorMessage {
        Section {
          Text(errorMessage)
            .font(.footnote)
            .foregroundStyle(FolioStyle.danger)
        }
      }
      Section {
        Button(action: {}) {
          Button("Logout", role: .destructive, action: logout)
        }
      }
    }
    .navigationTitle("Settings")
    .navigationBarTitleDisplayMode(.inline)
  }
}

#Preview("設定") {
  NavigationStack {
    SettingsView(errorMessage: nil, logout: {})
  }
}
