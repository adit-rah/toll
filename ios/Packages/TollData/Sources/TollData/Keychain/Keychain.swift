import Foundation
import Security
import Synchronization

/// Values that must outlive a reinstall (MVP spec P-4): the Keychain survives deleting the app.
public struct Keychain: Sendable {
  public enum Key: String, Sendable {
    case trialStart
  }

  /// Where an item lives. `appleID` is an iCloud Keychain item (`kSecAttrSynchronizable`): Apple's
  /// end-to-end-encrypted store for the Apple ID, never a Dusk server (D78). With iCloud Keychain
  /// off it stays on this phone.
  public enum Scope: Sendable {
    case thisPhone, appleID
  }

  let service: String
  private let memory: Memory?

  public init(service: String = "com.advan.toll") {
    self.service = service
    memory = nil
  }

  /// For previews and demo launches: an unsigned simulator build has no Keychain to write to
  /// (docs/renders.md), and a preview must never read or replace the real value.
  public static func inMemory() -> Keychain {
    Keychain(service: "memory", memory: Memory())
  }

  private init(service: String, memory: Memory) {
    self.service = service
    self.memory = memory
  }

  public func string(_ key: Key, in scope: Scope = .thisPhone) -> String? {
    if case .found(let item) = lookup(key, in: scope) { return item.text }
    return nil
  }

  /// An item that's there, with its text if it is text, and when it was last written.
  public struct Item: Sendable, Equatable {
    public var text: String?
    public var writtenAt: Date
  }

  /// `unknown` when the Keychain answered with anything but the item or "not found" (locked, busy,
  /// interrupted): never read as missing, so nothing is written over an item that is there (#140).
  public enum Lookup: Sendable, Equatable {
    case found(Item)
    case missing
    case unknown
  }

  public func lookup(_ key: Key, in scope: Scope = .thisPhone) -> Lookup {
    lookup(account: key.rawValue, in: scope)
  }

  /// By account name, for items named at run time: the night ledger's, one a year (D143).
  public func lookup(account: String, in scope: Scope) -> Lookup {
    if let memory {
      return memory.values.withLock { $0[Memory.Slot(account: account, scope: scope)] }
        .map(Lookup.found) ?? .missing
    }
    var query = base(account, scope)
    query[kSecReturnData as String] = true
    query[kSecReturnAttributes as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var result: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    if status == errSecItemNotFound { return .missing }
    guard status == errSecSuccess, let attributes = result as? [String: Any] else {
      return .unknown
    }
    let data = attributes[kSecValueData as String] as? Data
    // The Keychain stamps every item; "now" stands in only if it ever didn't.
    let written =
      attributes[kSecAttrModificationDate as String] as? Date
      ?? attributes[kSecAttrCreationDate as String] as? Date ?? Date()
    return .found(
      Item(text: data.flatMap { String(data: $0, encoding: .utf8) }, writtenAt: written))
  }

  public func set(_ value: String?, for key: Key, in scope: Scope = .thisPhone) {
    set(value, account: key.rawValue, in: scope)
  }

  /// Whether the Keychain took it: the ledger's switch keeps this phone's choice leading until
  /// iCloud's copy has it (D147).
  @discardableResult
  public func set(_ value: String?, account: String, in scope: Scope) -> Bool {
    if let memory {
      memory.values.withLock {
        $0[Memory.Slot(account: account, scope: scope)] = value.map {
          Item(text: $0, writtenAt: Date())
        }
      }
      return true
    }
    guard let value else {
      let status = SecItemDelete(base(account, scope) as CFDictionary)
      return status == errSecSuccess || status == errSecItemNotFound
    }
    // An item that's there is changed in place: deleting it first would sync the deletion to every
    // phone even when the add after it failed (D143).
    let changed = SecItemUpdate(
      base(account, scope) as CFDictionary,
      [kSecValueData as String: Data(value.utf8)] as CFDictionary)
    guard changed == errSecItemNotFound else { return changed == errSecSuccess }
    var query = base(account, scope)
    query[kSecValueData as String] = Data(value.utf8)
    // A synced item can't be tied to this device.
    query[kSecAttrAccessible as String] =
      scope == .appleID
      ? kSecAttrAccessibleAfterFirstUnlock : kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
  }

  /// Toll's session token and device id: useless now its server is gone, and the Keychain keeps them
  /// through reinstalls (decisions D28).
  public func removeTollItems() {
    guard memory == nil else { return }
    for account in ["sessionToken", "deviceId"] {
      let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: service,
        kSecAttrAccount as String: account,
      ]
      SecItemDelete(query as CFDictionary)
    }
  }

  /// Without `kSecAttrSynchronizable` a query matches only this phone's items, so the two scopes
  /// never read or delete each other's.
  private func base(_ account: String, _ scope: Scope) -> [String: Any] {
    var query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
    if scope == .appleID { query[kSecAttrSynchronizable as String] = true }
    return query
  }
}

private final class Memory: Sendable {
  struct Slot: Hashable {
    let account: String
    let scope: Keychain.Scope
  }
  let values = Mutex<[Slot: Keychain.Item]>([:])
}
