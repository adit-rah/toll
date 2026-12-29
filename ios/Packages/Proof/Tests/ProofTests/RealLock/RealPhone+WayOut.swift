import Foundation
import Promises

@testable import LockDevice
@testable import LockRules

extension RealPhone {
  /// The app can't open, so the lock isn't asked: the way out that asks only iPhone. Only on a phone
  /// that runs the lock's own code for iPhone. Called inside `lock`.
  func cantOpen() {
    guard let iphone = phone as? MadeUpIPhone else { return }
    iphone.now = wall
    let book = seen()
    var counting: (since: Date, urgent: Int)?
    if let night = book.night, let note = book.note, night.since <= wall, wall < night.span.unlock {
      counting = (night.since, note.urgent + 1)
    }
    watch.wayOutBegins()
    // Refused, it waits and opens again, and a look that was going on may run meanwhile.
    // Nobody else is at it meanwhile.
    nonisolated(unsafe) let disk = iphone
    let way = BareWayOut(
      iphone, clock: { iphone.now }, disk: { disk }, look: { self.wake(.place) },
      wait: { _ in self.wake(.app) }, forget: { iphone.removeAnswer() })
    let opened = way.open(at: wall, in: iphone.calendar)
    let until = opened.locksAgain?.ISO8601Format() ?? "with no timer"
    watch.step("\(wall.ISO8601Format()) the app can't open, the way out: \(phone.shield), \(until)")
    watch.wayOut(
      locksAgainIn: opened.locksAgain.map { $0.timeIntervalSince(wall) }, isShut: phone.isShut(),
      real: real, wall: wall, counting: counting)
    guard let end = opened.locksAgain else { return }
    // The lock's own "It's urgent", for the same tap, comes through after all.
    if chance(40) {
      let tapped = wall
      arrive(at: Date(timeIntervalSinceReferenceDate: real + Double(1 + roll(20))))
      wake(.tap, .unlock(.urgent), asked: tapped)
    } else if counting != nil, chance(20) {
      arrive(at: Date(timeIntervalSinceReferenceDate: real + Double(5 + roll(60))))
      wake(.app, .unlock(.urgent))
    }
    if chance(30) { calledEarly(end, iphone) }
  }

  /// iPhone calls the way out's timer a second early with its list of timers hidden, and something
  /// else wakes the lock in that second.
  private func calledEarly(_ end: Date, _ iphone: MadeUpIPhone) {
    let ends = "wayout.\(Int(end.timeIntervalSince1970))"
    guard let name = phone.timers.keys.first(where: { $0.hasPrefix(ends) }) else { return }
    let early = end.timeIntervalSinceReferenceDate - 1 - ahead
    guard early > real else { return }
    arrive(at: Date(timeIntervalSinceReferenceDate: early))
    iphone.hidesTimers = true
    defer { iphone.hidesTimers = false }
    wake(.timer(name, isStart: true))
    let wasShut = phone.isShut()
    wake(.app)
    if wasShut, !phone.isShut() {
      watch.fault("apps opened again in the way out's last second", "after it locked them")
    }
  }
}
