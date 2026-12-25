#if canImport(Security)
  import EarlierFiles
  import Foundation
  import SavedFiles
  import Security

  /// What the app keeps in the Keychain, on this phone and in iCloud Keychain.
  public struct Keychain: Sendable {
    private static let service = "saved"

    public init() {}

    /// This phone's mark. Items kept "this device only" never move to another phone, not in a backup
    /// and not when one iPhone is set up from another.
    public var mark: PhoneMark {
      let item: @Sendable () -> [CFString: Any] = {
        [
          kSecClass: kSecClassGenericPassword, kSecAttrService: Self.service,
          kSecAttrAccount: Saved.whichPhone.file.id, kSecUseDataProtectionKeychain: true,
        ]
      }
      return PhoneMark(
        look: { Self.look(item()) },
        keep: { mark in
          var new = item()
          new[kSecValueData] = Data(mark.utf8)
          new[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
          return SecItemAdd(new as CFDictionary, nil) == errSecSuccess
        })
    }

    /// Whatever the earlier app left here and not in iCloud Keychain: that its setup was finished, or
    /// copies of its nights. None of it moves to another phone.
    public var earlierSetUpHere: KeychainLook {
      Self.look([
        kSecClass: kSecClassGenericPassword, kSecAttrService: EarlierNames.keychain,
        kSecAttrSynchronizable: false,
        kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        kSecUseDataProtectionKeychain: true,
      ])
    }

    /// The earlier app's copies of its nights, one for each year and place. Nil when it doesn't answer.
    public func earlierNights() -> [String]? {
      guard let items = all() else { return nil }
      let names = items.compactMap { item -> [CFString: Any]? in
        guard item[kSecAttrService as String] as? String == EarlierNames.keychain,
          let account = item[kSecAttrAccount as String] as? String,
          account.hasPrefix(EarlierNames.nightsByYear),
          Int(account.dropFirst(EarlierNames.nightsByYear.count)) != nil
        else { return nil }
        return Self.query(for: item)
      }
      var texts: [String] = []
      for name in names {
        switch Self.look(name) {
        case .found(let text): texts.append(text)
        case .nothing: break
        case .shut: return nil
        }
      }
      return texts
    }

    /// Erases every item, whoever wrote it, here and in iCloud Keychain, but what `Saved.goes` leaves.
    public func erase() -> Bool {
      erase { Saved.goes(from: $0) }
    }

    /// Once nothing waits to be closed any more.
    public func forgetClosedBox() {
      _ = erase { Saved.goesOnceClosed(from: $0) }
    }

    private func erase(_ goes: ([KeychainName]) -> Set<KeychainName>) -> Bool {
      func left() -> [[String: Any]]? {
        guard let items = all() else { return nil }
        let names = goes(items.map(Self.name(of:)))
        return items.filter { names.contains(Self.name(of: $0)) }
      }
      for item in left() ?? [] { SecItemDelete(Self.query(for: item) as CFDictionary) }
      return left()?.isEmpty == true
    }

    private static func isEmpty(_ status: OSStatus) -> Bool {
      // A simulator build is signed with nothing, so its Keychain refuses. There it counts as empty.
      #if targetEnvironment(simulator)
        if status == errSecMissingEntitlement { return true }
      #endif
      return status == errSecItemNotFound
    }

    private static func name(of item: [String: Any]) -> KeychainName {
      KeychainName(
        service: item[kSecAttrService as String] as? String,
        account: item[kSecAttrAccount as String] as? String,
        isSynced: (item[kSecAttrSynchronizable as String] as? NSNumber)?.boolValue == true)
    }

    private func all() -> [[String: Any]]? {
      let wanted: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrSynchronizable: kSecAttrSynchronizableAny,
        kSecReturnAttributes: true, kSecMatchLimit: kSecMatchLimitAll,
        kSecUseDataProtectionKeychain: true,
      ]
      var found: CFTypeRef?
      let status = SecItemCopyMatching(wanted as CFDictionary, &found)
      if Self.isEmpty(status) { return [] }
      return status == errSecSuccess ? found as? [[String: Any]] : nil
    }

    private static func query(for item: [String: Any]) -> [CFString: Any] {
      var query: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecUseDataProtectionKeychain: true,
      ]
      for key in [kSecAttrService, kSecAttrAccount, kSecAttrAccessGroup, kSecAttrSynchronizable] {
        query[key] = item[key as String]
      }
      return query
    }

    private static func look(_ item: [CFString: Any]) -> KeychainLook {
      var wanted = item
      wanted[kSecReturnData] = true
      var found: CFTypeRef?
      let status = SecItemCopyMatching(wanted as CFDictionary, &found)
      if isEmpty(status) { return .nothing }
      switch status {
      case errSecSuccess:
        return .found((found as? Data).map { String(decoding: $0, as: UTF8.self) } ?? "")
      default: return .shut
      }
    }
  }
#endif
