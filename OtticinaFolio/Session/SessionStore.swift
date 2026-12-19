import Foundation
import Security

struct Session: Codable {
  let serverURL: URL
  var tokens: Tokens
}

struct SessionStore {
  /// Keychainに保存するデータの検索条件
  private var query: [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: Bundle.main.bundleIdentifier ?? "OtticinaFolio",
      kSecAttrAccount as String: "folio-session",
    ]
  }

  /// セッションの読み出し
  func load() throws -> Session? {
    var request = query
    request[kSecReturnData as String] = true
    request[kSecMatchLimit as String] = kSecMatchLimitOne
    var result: CFTypeRef?
    let status = SecItemCopyMatching(request as CFDictionary, &result)
    // no session data
    if status == errSecItemNotFound { return nil }
    // load error
    guard status == errSecSuccess, let data = result as? Data else { throw StorageError.failed }
    // load success
    return try JSONDecoder().decode(Session.self, from: data)
  }

  /// セッションの保存
  func save(_ session: Session) throws {
    let data = try JSONEncoder().encode(session)
    // update or insert
    let status = SecItemUpdate(
      query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
    if status == errSecItemNotFound {
      var item = query
      item[kSecValueData as String] = data
      item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
      guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else {
        throw StorageError.failed
      }
    } else if status != errSecSuccess {
      throw StorageError.failed
    }
  }

  // セッションの削除
  func delete() throws {
    let status = SecItemDelete(query as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else { throw StorageError.failed }
  }
}

enum StorageError: LocalizedError {
  case failed
  var errorDescription: String? { String(localized: "Unable to securely store login information.") }
}
