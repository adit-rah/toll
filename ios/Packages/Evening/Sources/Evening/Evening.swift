import Foundation
import Promises
import SavedFiles

/// Keeps free time and tomorrow's tasks. One program writes it, the app.
public struct Evening: Sendable {
  private let store: SavedStore<EveningKept>

  public init?(_ saved: Saved, in folder: URL, disk: any Disk = PhoneDisk()) {
    guard let store = SavedStore<EveningKept>(saved, in: folder, disk: disk) else { return nil }
    self.store = store
  }

  /// What can't be read shows as nothing, and is never written over.
  private var kept: EveningKept { store.read().value ?? EveningKept() }

  /// Fills in what this part knows.
  public func fill(_ now: inout Snapshot) {
    var kept = kept
    // Written only when the plan's times differ from the last ones held.
    var noted = kept
    if noted.note(now) {
      _ = store.change { value in
        var changed = value ?? EveningKept()
        if changed.note(now) { value = changed }
      }
      kept = noted
    }
    now.freeNights = FreeTime.past(now, kept)
    now.freeTime = FreeTime.tonight(now, kept)
    now.lastFreeTime = FreeTime.toAskAbout(now, kept)
  }

  /// The minutes that may be added to free time now.
  public func offered(_ now: Snapshot) -> [Int] { FreeTime.offered(now, kept) }

  /// False when nothing was written: the command isn't this part's, or doesn't hold now.
  @discardableResult
  public func carryOut(_ command: EveningCommand, _ now: Snapshot) -> Bool {
    var done = false
    let wrote = store.change { kept in
      var value = kept ?? EveningKept()
      done = value.apply(command, now)
      if done { kept = value }
    }
    return done && wrote == .saved
  }
}

extension EveningKept {
  private static let weeksKept = 21

  mutating func apply(_ command: EveningCommand, _ now: Snapshot) -> Bool {
    switch command {
    case .addFreeTime(let minutes):
      guard FreeTime.offered(now, self).contains(minutes) else { return false }
      change(now.night) { $0.added += minutes }
    case .endFreeTime:
      guard let free = FreeTime.tonight(now, self), now.now < free.end else { return false }
      change(now.night) { $0.ended = now.now }
    case .freeTimeWas(let well):
      guard answered != now.night else { return false }
      answered = now.night
      spent = spent.suffix(Self.weeksKept - 1) + [.init(night: now.night, well: well)]
    case .stopAskingAboutFreeTime: neverAsk = true
    // The usual times are the plan's, set with `.plan(.setLine)`. Naps and going out are elsewhere.
    default: return false
    }
    return true
  }

  private mutating func change(_ night: Night, _ edit: (inout FreeChange) -> Void) {
    if let old = tonight, old.night != night {
      past = past.suffix(Self.weeksKept - 1) + [old]
    }
    var change =
      tonight?.night == night ? tonight ?? FreeChange(night: night) : FreeChange(night: night)
    edit(&change)
    tonight = change
  }
}
