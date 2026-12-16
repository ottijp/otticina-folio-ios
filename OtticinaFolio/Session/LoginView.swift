import SwiftUI

struct LoginView: View {
  @Binding var serverURL: String
  @Binding var secret: String
  @FocusState private var focusField: Field?
  let isLoading: Bool
  let errorMessage: String?
  let login: () -> Void

  private enum Field: Hashable {
    case serverURL
    case secret
  }

  var body: some View {
    Form {
      Section {
        Text("Otticina Folio")
          .font(.largeTitle)
          .listRowBackground(Color.clear)
      }

      Section(header: Text("Server URL")) {
        TextField("Server URL", text: $serverURL, prompt: Text("https://example.com"))
          .keyboardType(.URL)
          .textContentType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .contentShape(Rectangle())
          .onTapGesture(perform: { focusField = .serverURL })
          .focused($focusField, equals: .serverURL)
      }

      Section(header: Text("Login secret")) {
        SecureField("Login secret", text: $secret, prompt: Text(""))
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .contentShape(Rectangle())
          .onTapGesture(perform: { focusField = .secret })
          .focused($focusField, equals: .secret)
      }

      if let errorMessage {
        Section {
          Text(errorMessage)
            .font(.footnote)
            .foregroundStyle(FolioStyle.danger)
            .listRowBackground(Color.clear)
        }
      }

      Section {
        Button(action: {}) {
          Button(action: login) {
            HStack {
              Spacer()
              if isLoading { ProgressView() }
              Text("Login").fontWeight(.semibold)
              Spacer()
            }
          }
          .disabled(isLoading || serverURL.isEmpty || secret.isEmpty)
        }
        .listRowBackground(Color.clear)
      }
    }
  }
}

#Preview("ログイン") {
  @Previewable @State var serverURL = ""
  @Previewable @State var secret = ""

  NavigationStack {
    LoginView(serverURL: $serverURL, secret: $secret, isLoading: false, errorMessage: nil) {}
  }
}

#Preview("ローディング") {
  NavigationStack {
    LoginView(
      serverURL: .constant("https://example.com"),
      secret: .constant("secret"),
      isLoading: true,
      errorMessage: nil
    ) {}
  }
}

#Preview("エラー") {
  NavigationStack {
    LoginView(
      serverURL: .constant("https://example.com"),
      secret: .constant("secret"),
      isLoading: false,
      errorMessage: "サーバとの通信に失敗しました．"
    ) {}
  }
}
