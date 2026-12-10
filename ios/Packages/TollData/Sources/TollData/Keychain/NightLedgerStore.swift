import Foundation
import Synchronization
import TollCore

/// Dusk's own record of each night (D143), kept as the free nights' start is (D78): in this phone's
/// Keychain, which outlives deleting the app, and as an iCloud Keychain item, which follows the
/// Apple ID to a new phone, end-to-end encrypted, never on a Dusk server. One item a year in each,
/// account `nights.<year>` (Gregorian), and the person's switch, `nights.keep` (D147). The rules
/// are TollCore's `NightLedger` and `LedgerSwitch`; this only reads and writes.
public struct NightLedgerStore: Sendable {
  let keychain: Keychain

  public init(keychain: Keychain = Keychain()) {
    self.keychain = keychain
  }

  /// After the app records the nights. Kept: the ledger's nights the night log lacks from before
  /// this phone's own first night go back into it, then every night in the log goes into both
  /// copies. Not kept: every year's items are erased from both, and nothing comes back. Returns
  /// how many nights came back, or nil if one couldn't be written or the switch couldn't be read.
  @discardableResult
  public func sync(
    log: NightLog = NightLog(), now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> Int? {
    Self.serial.withLock { _ in
      syncing(log: log, now: now, calendar: calendar, config: config)
    }
  }

  /// One at a time in this process, the switch's `keep` included, so no write lands after an
  /// erase, and no pass reads the switch halfway through a change (D147).
  private static let serial = Mutex(())

  private func syncing(log: NightLog, now: Date, calendar: Calendar, config: TollConfig) -> Int? {
    let years = years(now: now, calendar: calendar, config: config)
    switch settle() {
    case .wait: return nil
    case .erase:
      erase(years)
      return 0
    case .write: break
    }
    let scopes: [Keychain.Scope] = [.thisPhone, .appleID]
    var readings: [Int: [Keychain.Scope: NightLedger.Reading]] = [:]
    for year in years {
      for scope in scopes { readings[year, default: [:]][scope] = read(year, scope) }
    }
    let held = years.flatMap { year in
      NightLedger.nights(in: scopes.compactMap { readings[year]?[$0] }, year: year)
    }
    let back = log.restore(
      NightLedger.restorable(held, log: log.lines(), now: now, calendar: calendar),
      calendar: calendar)
    let lines = log.lines()
    let nights = NightLedger.nights(fromLog: lines, calendar: calendar, config: config)
    let share = NightLedger.mayShare(log: lines, now: now, calendar: calendar, config: config)
    for (year, copies) in readings {
      for (scope, reading) in copies {
        guard
          let text = NightLedger.update(
            reading, year: year, with: nights, create: scope == .thisPhone || share)
        else { continue }
        // Again before each write: another phone may have turned it off since (D147). An
        // unanswered read stops the pass and erases nothing.
        switch switchReading.action {
        case .write: break
        case .erase:
          erase(years)
          return back
        case .wait: return back
        }
        keychain.set(text, account: Self.account(year), in: scope)
      }
    }
    return back
  }

  /// Whether the ledger is kept, as Settings shows it; nil when the Keychain didn't answer.
  public var keeping: Bool? {
    switch switchReading.choice {
    case .keep: true
    case .stop: false
    case .unknown: nil
    }
  }

  /// The person's choice, in both copies. This phone's is written first, marked as waiting for
  /// iCloud, so it leads here until iCloud's copy has it; a failed iCloud write is tried again at
  /// the next pass (`LedgerSwitch.settled`). Turning it off erases every year's items at once;
  /// turning it on lets the next `sync` start a fresh record from this phone's night log.
  public func keep(_ keep: Bool, now: Date, calendar: Calendar, config: TollConfig = .defaults) {
    Self.serial.withLock { _ in
      keychain.set(LedgerSwitch.chosen(keep), account: Self.switchAccount, in: .thisPhone)
      let value = keep ? LedgerSwitch.keep : LedgerSwitch.stop
      if keychain.set(value, account: Self.switchAccount, in: .appleID) {
        keychain.set(value, account: Self.switchAccount, in: .thisPhone)
      }
      if !keep { erase(years(now: now, calendar: calendar, config: config)) }
    }
  }

  static func account(_ year: Int) -> String { "nights.\(year)" }
  static let switchAccount = "nights.keep"

  private func years(now: Date, calendar: Calendar, config: TollConfig) -> ClosedRange<Int> {
    let first = config.ledger.firstYear
    return first...max(first, NightLedger.year(now, calendar: calendar) + 1)
  }

  /// The choice as both copies have it, after making them agree (`LedgerSwitch.settled`).
  private func settle() -> LedgerSwitch.Action {
    let reading = switchReading
    let settled = reading.settled
    var reached = true
    if let value = settled.appleID {
      reached = keychain.set(value, account: Self.switchAccount, in: .appleID)
    }
    if let value = settled.thisPhone, reached || !settled.confirms {
      keychain.set(value, account: Self.switchAccount, in: .thisPhone)
    }
    return reading.action
  }

  private var switchReading: LedgerSwitch {
    func read(_ scope: Keychain.Scope) -> (LedgerSwitch.Reading, Date?) {
      switch keychain.lookup(account: Self.switchAccount, in: scope) {
      case .missing: (LedgerSwitch.Reading.none, nil)
      case .unknown: (LedgerSwitch.Reading.unknown, nil)
      case .found(let item): (LedgerSwitch.Reading.text(item.text), item.writtenAt)
      }
    }
    let (here, hereWritten) = read(.thisPhone)
    let (cloud, cloudWritten) = read(.appleID)
    return LedgerSwitch(
      thisPhone: here, appleID: cloud, thisPhoneWritten: hereWritten, appleIDWritten: cloudWritten)
  }

  /// Every year's items that are there, in both copies. An item the Keychain didn't answer for is
  /// left for the next pass, which erases it while the switch stays off.
  private func erase(_ years: ClosedRange<Int>) {
    for year in years {
      for scope in [Keychain.Scope.thisPhone, .appleID] {
        guard case .found = keychain.lookup(account: Self.account(year), in: scope) else {
          continue
        }
        keychain.set(nil, account: Self.account(year), in: scope)
      }
    }
  }

  private func read(_ year: Int, _ scope: Keychain.Scope) -> NightLedger.Reading {
    switch keychain.lookup(account: Self.account(year), in: scope) {
    case .missing: .none
    case .unknown: .unknown
    case .found(let item): item.text.map(NightLedger.Reading.text) ?? .unreadable
    }
  }
}
