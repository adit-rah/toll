#if canImport(Security)
  import Foundation
  import Security
  import ShopRules

  /// iCloud Keychain, for what travels to someone's other iPhones.
  public struct CloudKeychain: Travelling {
    private let service: String

    /// The service is the one the list of saved files knows gifts by.
    public init(service: String = "gifts") { self.service = service }

    private struct Failure: Error { let status: OSStatus }

    private func query(_ name: String?) -> [CFString: Any] {
      var query: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrService: service,
        kSecAttrSynchronizable: true, kSecUseDataProtectionKeychain: true,
      ]
      query[kSecAttrAccount] = name
      return query
    }

    public func items(_ prefix: String) throws -> [String: Data] {
      var wanted = query(nil)
      wanted[kSecReturnAttributes] = true
      wanted[kSecReturnData] = true
      wanted[kSecMatchLimit] = kSecMatchLimitAll
      var found: CFTypeRef?
      let status = SecItemCopyMatching(wanted as CFDictionary, &found)
      if status == errSecItemNotFound { return [:] }
      guard status == errSecSuccess, let all = found as? [[String: Any]] else {
        throw Failure(status: status)
      }
      var items: [String: Data] = [:]
      for one in all {
        if let name = one[kSecAttrAccount as String] as? String, name.hasPrefix(prefix),
          let data = one[kSecValueData as String] as? Data
        {
          items[name] = data
        }
      }
      return items
    }

    public func write(_ data: Data, to name: String) throws {
      var status = SecItemUpdate(
        query(name) as CFDictionary, [kSecValueData: data] as CFDictionary)
      if status == errSecItemNotFound {
        var item = query(name)
        item[kSecValueData] = data
        item[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlock
        status = SecItemAdd(item as CFDictionary, nil)
      }
      guard status == errSecSuccess else { throw Failure(status: status) }
    }

    public func remove(_ name: String) throws {
      let status = SecItemDelete(query(name) as CFDictionary)
      guard status == errSecSuccess || status == errSecItemNotFound else {
        throw Failure(status: status)
      }
    }
  }
#endif
