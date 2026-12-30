import Foundation
import Promises

@testable import LockRules

/// What happens to a phone now and then.
extension MadeUpLife {
  /// Some phones also fill up, or lose or spoil the lock's file.
  mutating func theDiskFails() {
    guard hasBadDisk else { return }
    if !lived.phone.canWrite {
      guard Int.random(in: 0..<6, using: &disk) == 0 else { return }
      lived.phone.canWrite = true
      story.append(.happened("there's room again"))
      return
    }
    switch Int.random(in: 0..<120, using: &disk) {
    case 0, 1:
      lived.phone.canWrite = false
      story.append(.happened("the disk is full"))
    case 2:
      lived.happens(.gone)
      story.append(.happened("the file is gone"))
    case 3:
      lived.happens(.damaged)
      story.append(.happened("the file is damaged"))
    default: return
    }
    promised = nil
    held = nil
    free = nil
  }

  /// They're told, and choose their apps and times again.
  mutating func setUpAgain() {
    guard lived.phone.canWrite, lived.phone.access == .allowed else { return }
    if lived.book.needsApps { look(.choose(AppChoice(data: Data([3]), count: 5)), .app) }
    if wrong == nil, lived.book.usual == nil { look(.setUsual(hours(moved: 0)), .app) }
  }

  mutating func somethingHappens() {
    held = nil
    free = nil
    switch Int.random(in: 0..<6, using: &dice) {
    case 0:
      let zone = (around?.zones ?? Self.places).randomElement(using: &dice) ?? "GMT"
      lived.calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
      story.append(.happened("flies to \(zone)"))
    case 1:
      lived.phone.ticks = Ticks(boot: "\(realSeconds)", seconds: 0)
      unseen.restarted = true
      story.append(.happened("restarts"))
      // Until it's unlocked once, no file can be read.
      if lived.phone.saved == .book, chance(50) {
        lived.phone.saved = .unreadable
        for call in lived.phone.calls(at: lived.now) {
          lived.run.wake(call, id: lived.newID(), at: lived.now)
        }
        lived.phone.saved = .book
      }
    case 2:
      setsTheClock(by: Double(Int.random(in: -600...600, using: &dice)) * 60)
    case 3:
      lived.phone.access = lived.phone.access == .allowed ? .off : .allowed
      story.append(.happened("access is \(lived.phone.access)"))
    case 4:
      lived.phone.timers = [:]
      // An old call can still come in after that.
      if !hasBadDisk { late = [] }
      story.append(.happened("iPhone drops every timer"))
    default:
      let isInside = chance(60)
      lived.phone.places = [home.id: isInside]
      look(nil, .place)
      lived.phone.places = [:]
    }
  }

  mutating func setsTheClock(by seconds: Double) {
    held = nil
    free = nil
    lived.now += seconds
    unseen.setBy += seconds
    setBy += seconds
    story.append(.happened("sets the clock by \(seconds)"))
  }

  /// Since the last look that ended.
  struct Unseen {
    var restarted = false
    var setBy = 0.0
    /// A program was stopped halfway, and may have written down what it saw.
    var wasStopped = false
  }

  /// A clock that was set while no look came between that and a restart. The phone counts its seconds
  /// from its last start, so nothing on it says that the clock was set, or how far.
  enum Hidden {
    case wentBack
    case set(by: Double, mayBeSeen: Bool)
  }

  func hiddenByARestart() -> Hidden? {
    guard unseen.restarted, unseen.setBy != 0 else { return nil }
    if lived.now < lastLook - LockNumbers.clockMoved { return .wentBack }
    return .set(by: unseen.setBy, mayBeSeen: unseen.wasStopped)
  }

  mutating func daytime() -> DaytimeLock {
    let from = TimeOfDay(minutes: 10 * Int.random(in: 0..<144, using: &dice))
    if around != nil {
      // Short ones, on several at once, and half of them where the clocks change.
      let near = TimeOfDay(minutes: 5 * Int.random(in: 0..<40, using: &dice))
      let start = chance(50) ? near : from
      return DaytimeLock(
        id: [home.id, more.0, more.1].randomElement(using: &dice) ?? home.id, name: "",
        weekdays: Set(1...7), from: start,
        to: start.adding(Int.random(in: 15...60, using: &dice)))
    }
    return DaytimeLock(
      id: home.id, name: "", weekdays: [2, 3, 4, 5, 6], from: from,
      to: from.adding(Int.random(in: 15...300, using: &dice)),
      place: chance(30) ? home.id : nil)
  }
}
