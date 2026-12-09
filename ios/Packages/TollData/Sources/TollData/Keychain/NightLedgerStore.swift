import Foundation
import TollCore

/// Dusk's own record of each night (D143), kept as the free nights' start is (D78): in this phone's
/// Keychain, which outlives deleting the app, and as an iCloud Keychain item, which follows the
/// Apple ID to a new phone, end-to-end encrypted, never on a Dusk server. One item a year in each,
/// account `nights.<year>` (Gregorian). The rules are TollCore's `NightLedger`; this only reads and
/// writes.
public struct NightLedgerStore: Sendable {
  let keychain: Keychain

  public init(keychain: Keychain = Keychain()) {
    self.keychain = keychain
  }

  /// After the app records the nights: the ledger's nights the night log lacks from before this
  /// phone's own first night go back into it, then every night in the log goes into both copies.
  /// Returns how many came back, or nil if one couldn't be written.
  @discardableResult
  public func sync(
    log: NightLog = NightLog(), now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> Int? {
    let first = config.ledger.firstYear
    let years = first...max(first, NightLedger.year(now, calendar: calendar) + 1)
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
        keychain.set(text, account: Self.account(year), in: scope)
      }
    }
    return back
  }

  static func account(_ year: Int) -> String { "nights.\(year)" }

  private func read(_ year: Int, _ scope: Keychain.Scope) -> NightLedger.Reading {
    switch keychain.lookup(account: Self.account(year), in: scope) {
    case .missing: .none
    case .unknown: .unknown
    case .found(let item): item.text.map(NightLedger.Reading.text) ?? .unreadable
    }
  }
}
