import Foundation
import Promises

/// What a new iPhone starts with: times, rules and "Just the lock", and nothing else. No apps, because the ones chosen
/// mean nothing on another phone. No places, because they never leave this one. Nothing about a night,
/// a pause or health.
public struct SettingsCopy: Codable, Sendable, Equatable {
  /// The phone it was written on.
  public let phone: String?
  public let usual: UsualHours?
  public let rules: NightRules
  public let daytime: [DaytimeLock]
  /// Nil in a copy written before it was kept, or while the plan hasn't said.
  public var justTheLock: Bool?

  public init(
    usual: UsualHours?, rules: NightRules, daytime: [DaytimeLock], phone: String?,
    justTheLock: Bool? = nil
  ) {
    self.justTheLock = justTheLock
    self.phone = phone
    self.usual = usual
    self.rules = rules
    self.daytime = daytime
  }

  public init(of lock: some LockPart, phone: String?) {
    self.init(usual: lock.usual(), rules: lock.rules(), daytime: lock.daytime(), phone: phone)
  }

  /// What to send a lock that knows nothing.
  public var commands: [LockCommand] {
    let hours = usual.map { [LockCommand.setUsual($0)] } ?? []
    return hours + [.setRules(rules)]
      + daytime.map { lock in
        var lock = lock
        // Without its place it would lock everywhere.
        if lock.place != nil {
          lock.place = nil
          lock.on = false
        }
        return .saveDaytime(lock)
      }
  }

  /// "Only at home" is on, and home stayed on the old phone. Until it's set again it locks everywhere.
  public var needsHome: Bool { rules.onlyAtHome }
}

/// The file those are in. It goes in a backup, so nothing else may be added to it.
public struct SettingsFile: Sendable {
  let store: any Storing<SettingsCopy>

  public init?(shared: URL, files: any Filing) {
    guard let store = files.open(.settings, in: shared, format: Format<SettingsCopy>())
    else { return nil }
    self.store = store
  }

  public init?(shared: URL, disk: any Disk = PhoneDisk()) {
    self.init(shared: shared, files: PlainFiles(disk))
  }

  /// After every change to the lock. A lock that isn't set up yet has nothing to say, and must not
  /// take the place of what came with a backup.
  @discardableResult
  public func keep(_ copy: SettingsCopy) -> Bool {
    guard copy.usual != nil else { return false }
    var copy = copy
    if case .value(let held) = store.read() {
      // The lock doesn't know it, so a change to the lock leaves it as it was.
      copy.justTheLock = copy.justTheLock ?? held.justTheLock
      if held == copy { return true }
    }
    return store.write(copy) == .saved
  }

  /// Beside settings already kept. There's nothing to keep it beside before the lock is set up.
  public func keep(justTheLock: Bool) {
    guard let held = read(), held.justTheLock != justTheLock else { return }
    // In one go: everything may be deleted between a read and a write, which would bring it back.
    _ = store.change { $0?.justTheLock = justTheLock }
  }

  public func read() -> SettingsCopy? { store.read().value }
}
