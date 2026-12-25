#if canImport(Security)
  import Foundation
  import PostOffice
  import Security

  /// The Keychain. Readable after the first unlock, so a note can be opened while the phone is locked.
  public struct KeychainSafe: Safe {
    private let service: String
    private let group: String?
    private let synced: Bool

    /// `synced` carries an item to the person's other iPhones through iCloud Keychain. `group` is the
    /// Keychain group the app shares with the extension that opens notes.
    public init(service: String = "post", group: String?, synced: Bool) {
      self.service = service
      self.group = group
      self.synced = synced
    }

    private struct Failure: Error { let status: OSStatus }

    private func query(_ name: String) -> [CFString: Any] {
      var query: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: name,
        kSecAttrSynchronizable: synced, kSecUseDataProtectionKeychain: true,
      ]
      query[kSecAttrAccessGroup] = group
      return query
    }

    public func read(_ name: String) throws -> Data? {
      var wanted = query(name)
      wanted[kSecReturnData] = true
      var found: CFTypeRef?
      let status = SecItemCopyMatching(wanted as CFDictionary, &found)
      if status == errSecItemNotFound { return nil }
      guard status == errSecSuccess, let data = found as? Data else {
        throw Failure(status: status)
      }
      return data
    }

    public func names(startingWith prefix: String) throws -> [String] {
      var wanted = query("")
      wanted[kSecAttrAccount] = nil
      wanted[kSecReturnAttributes] = true
      wanted[kSecMatchLimit] = kSecMatchLimitAll
      var found: CFTypeRef?
      let status = SecItemCopyMatching(wanted as CFDictionary, &found)
      if status == errSecItemNotFound { return [] }
      guard status == errSecSuccess, let items = found as? [[String: Any]] else {
        throw Failure(status: status)
      }
      return items.compactMap { $0[kSecAttrAccount as String] as? String }
        .filter { $0.hasPrefix(prefix) }
    }

    public func write(_ data: Data?, to name: String) throws {
      guard let data else {
        let status = SecItemDelete(query(name) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
          throw Failure(status: status)
        }
        return
      }
      var status = SecItemUpdate(query(name) as CFDictionary, [kSecValueData: data] as CFDictionary)
      if status == errSecItemNotFound {
        var item = query(name)
        item[kSecValueData] = data
        // What isn't synced stays out of backups too.
        item[kSecAttrAccessible] =
          synced
          ? kSecAttrAccessibleAfterFirstUnlock : kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        status = SecItemAdd(item as CFDictionary, nil)
      }
      guard status == errSecSuccess else { throw Failure(status: status) }
    }
  }
#endif
