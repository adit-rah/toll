import Foundation
import Promises

@testable import LockRules

/// What happens to the phone or is done to the lock between two looks.
extension RealWatch {
  /// The way out asks only iPhone. Without its timer nothing is left that says it was used: the next
  /// look may lock again, and no record has it.
  mutating func wayOut(
    locksAgainIn seconds: Double?, isShut: Bool, real: Double, wall: Date,
    counting: (since: Date, urgent: Int)?
  ) {
    did("way out")
    if isShut { fault("the way out left apps shut", "") }
    promised = nil
    openUntil = seconds.map { real + $0 }
    guard seconds != nil, let night = counting else {
      owed = nil
      return
    }
    // In an open hour of help it unlocks nothing, so it isn't counted.
    if real < helpUntil {
      owed = nil
      return
    }
    // Two taps before any look are two. Within a minute of another urgent unlock it's the same tap.
    let before = owed?.since == night.since ? owed?.urgent : nil
    let isSameTap = real - lastUrgent < 60
    owed = (night.since, (before ?? night.urgent - 1) + (isSameTap ? 0 : 1), wall)
    lastUrgent = real
  }

  mutating func wayOutBegins() {
    promised = nil
    openUntil = nil
  }

  mutating func moved() { helpUnkept = nil }

  mutating func clockSet() {
    helpUnkept = nil
    owed = nil
    // A step of up to an hour may stretch or shorten what's left.
    if helpUntil > 0 { helpUntil += 3600 }
    openUntil = nil
    setSince = true
    done.insert("clock")
  }
  /// The clock is right again, and the lock that's on began by itself while it wasn't. It ends when the
  /// night they chose does, or it's over already, with a minute to look.
  mutating func onlyTheWrongClockBeganIt(opens: Double?, real: Double) {
    promised = opens ?? real - 62
    chosen = opens
  }
  mutating func did(_ what: String) { done.insert(what) }
  mutating func restarted() {
    helpUnkept = nil
    owed = nil
    openUntil = nil
    restartedSince = true
  }
  mutating func lostTheFile() {
    owed = nil
    done.insert("file")
    promised = nil
  }
  mutating func accessChanged(to access: Access) {
    accessWasOff = accessWasOff || access != .allowed
    promised = nil
  }
}
