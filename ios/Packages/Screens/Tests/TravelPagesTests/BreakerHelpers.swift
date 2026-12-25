import Foundation
import Promises

@testable import TravelPages

let tripStart = Night(year: 2027, month: 1, day: 11)

func drawnTitle(_ now: Snapshot) -> String {
  Travel.page(.newZone, .init(), now).title?.text.replacingOccurrences(of: "\u{a0}", with: " ")
    ?? ""
}

func drawnLead(_ now: Snapshot) -> String {
  Travel.page(.newZone, .init(), now).lead?.text.replacingOccurrences(of: "\u{a0}", with: " ") ?? ""
}

/// Taps OK and keeps what it sends, as the app would.
func sayOK(_ traveller: Traveller) {
  var state = Travel.State()
  for step in Travel.tap(.tap("ok"), on: .newZone, &state, traveller.snapshot) {
    if case .send(.own(let command)) = step { _ = traveller.own.keepZone(command) }
  }
}

extension Traveller {
  func snapshot(lock status: LockStatus) -> Snapshot {
    let real = snapshot
    return Snapshot(
      now: now, calendar: calendar, lock: status, usual: real.usual, plan: real.plan,
      situation: real.situation, facts: real.facts, sky: .toronto, own: own)
  }
}
