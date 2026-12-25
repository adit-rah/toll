#if os(iOS)
  import Foundation
  import Security

  /// How the app was about to be removed, kept in the Keychain because that outlives the app.
  enum Deleted {
    private static var query: [String: Any] {
      [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "phone-test.removed",
      ]
    }

    static var mark: (how: String, install: String)? {
      get {
        var read = query
        read[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(read as CFDictionary, &item) == errSecSuccess,
          let data = item as? Data
        else { return nil }
        let words = String(decoding: data, as: UTF8.self).split(separator: " ").map(String.init)
        return words.count == 2 ? (words[0], words[1]) : nil
      }
      set {
        SecItemDelete(query as CFDictionary)
        guard let newValue else { return }
        var add = query
        add[kSecValueData as String] = Data("\(newValue.how) \(newValue.install)".utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
      }
    }
  }
#endif
