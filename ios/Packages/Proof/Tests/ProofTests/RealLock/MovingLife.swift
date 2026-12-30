import Foundation
import Promises
import StandIns

@testable import LockRules
@testable import Proof

/// A life where time itself moves on most nights: the clocks go forward or back, or a flight crosses
/// zones during a lock. The lock, the unlock, "later" or the 5 minutes falls in the hour that
/// repeats or isn't there, and sometimes the phone is off while it happens.
struct MovingLife {
  /// Changes at 2 am, at 1 am, at midnight, and by half an hour.
  private static let homes = [
    "America/Toronto", "America/St_Johns", "Europe/London", "Australia/Sydney",
    "Australia/Lord_Howe", "America/Havana", "America/Santiago",
  ]
  private static let away = [
    "Asia/Tokyo", "America/Vancouver", "Asia/Kolkata", "Asia/Kathmandu", "Pacific/Chatham",
    "Europe/London", "Australia/Lord_Howe",
  ]

  private enum Thing {
    case phone(PhoneEvent)
    case ask(LockCommand)
  }

  private struct Change {
    let at: Date
    /// The time the clock showed as it changed, in minutes from midnight.
    let minute: Int
  }

  private var dice: Dice
  private let home: String
  private let person: Person
  private let dayPlaces = [UUID(), UUID(), UUID()]
  let phone: RealPhone

  init(seed: Int) {
    var dice = Dice(seed: UInt64(seed) &* 977 &+ 3)
    home = dice.pick(Self.homes)
    var person = People.all[seed % People.all.count]
    person.timeZone = home
    self.person = person
    self.dice = dice
    phone = RealPhone(person, seed: seed, isBad: false, onIPhone: true)
  }

  /// Each change of the clock is one night, and the night after it is one with flights.
  mutating func live(changes: Int = 10) async {
    let from = Date(timeIntervalSinceReferenceDate: Double(800_000_000 + dice.roll(20_000_000)))
    for change in Self.changes(in: home, after: from, count: changes) {
      await run(changeNight(change))
      await run(flightNight(change.at.addingTimeInterval(86_400)))
      if dice.chance(300) { await clockAhead(change.at.addingTimeInterval(3 * 86_400)) }
    }
  }

  private static func changes(in zone: String, after: Date, count: Int) -> [Change] {
    guard let zone = TimeZone(identifier: zone) else { return [] }
    var found: [Change] = []
    var hour = after
    while found.count < count, hour.timeIntervalSince(after) < 7 * 366 * 86_400 {
      let next = hour.addingTimeInterval(3600)
      let before = zone.secondsFromGMT(for: hour)
      if zone.secondsFromGMT(for: next) != before {
        var at = hour
        while zone.secondsFromGMT(for: at) == before { at += 60 }
        let shown = Int(at.timeIntervalSinceReferenceDate) + before
        found.append(Change(at: at, minute: (shown % 86_400 + 86_400) % 86_400 / 60))
      }
      hour = next
    }
    return found
  }

  private mutating func near(_ date: Date, _ minutes: Int) -> Date {
    date.addingTimeInterval(
      Double(dice.roll(2 * minutes + 1) - minutes) * 60 + Double(dice.roll(60)))
  }

  private static func time(_ minute: Int) -> TimeOfDay {
    TimeOfDay(minutes: (minute + 1440) % 1440)
  }

  private mutating func usual(_ lock: Int, _ unlock: Int) -> Thing {
    .ask(.setUsual(.init(every: .init(lock: Self.time(lock), unlock: Self.time(unlock)))))
  }

  private mutating func tap() -> Thing {
    .ask(
      dice.pick([
        .unlock(.fiveMinutes), .unlock(.fiveMinutes), .unlock(.urgent), .keepLocked, .lockAgain,
        .imUp, .skipTonight, .lockNow(from: .app), .undo(from: .app), .useUsualTonight,
      ]))
  }

  private mutating func changeNight(_ change: Change) -> [(at: Date, thing: Thing)] {
    let t = change.at
    let near5 = 5 * (dice.roll(29) - 14)
    var things: [(at: Date, thing: Thing)] = []
    func add(_ at: Date, _ thing: Thing) { things.append((at, thing)) }
    let day = t.addingTimeInterval(-14 * 3600)
    add(day, .phone(.opened))
    switch dice.roll(4) {
    case 0: add(day + 60, usual(change.minute + near5, change.minute + near5 + 480))
    case 1: add(day + 60, usual(change.minute - 420, change.minute + near5))
    case 2:
      add(day + 60, usual(change.minute - 90, change.minute + 420))
      add(t.addingTimeInterval(-3 * 3600), .ask(.lockLater(near(t, 60))))
    default:
      add(day + 60, usual(change.minute - 180, change.minute + 300))
      add(near(t.addingTimeInterval(-180), 3), .ask(.unlock(.fiveMinutes)))
      if dice.chance(500) { add(near(t.addingTimeInterval(-60), 3), .ask(.unlock(.urgent))) }
      add(near(t.addingTimeInterval(600), 8), .ask(.unlock(.fiveMinutes)))
    }
    for id in dayPlaces where dice.chance(350) {
      let from = change.minute + 5 * (dice.roll(31) - 20)
      let lock = DaytimeLock(
        id: id, name: "", weekdays: Set(1...7), from: Self.time(from),
        to: Self.time(from + 15 + dice.roll(46)))
      add(day + 120, .ask(.saveDaytime(lock)))
    }
    for _ in 0..<(3 + dice.roll(5)) { add(near(t, 70), .phone(.opened)) }
    for _ in 0..<dice.roll(5) { add(near(t, 240), tap()) }
    for _ in 0..<4 { add(near(t.addingTimeInterval(2 * 3600), 360), .phone(.woke)) }
    if dice.chance(150) {
      add(near(t, 300), .phone(.moved(dice.pick(Self.away))))
      add(t.addingTimeInterval(10 * 3600), .phone(.moved(home)))
    }
    if dice.chance(300) {
      // Off from before the change until after it: nothing is heard in between.
      let off = near(t.addingTimeInterval(-3600), 55)
      let on = near(t.addingTimeInterval(2 * 3600), 110)
      things.removeAll { $0.at > off && $0.at < on }
      add(on, .phone(.restarted))
    }
    add(t.addingTimeInterval(12 * 3600), .phone(.opened))
    return things
  }

  private mutating func flightNight(_ noon: Date) -> [(at: Date, thing: Thing)] {
    guard let zone = TimeZone(identifier: home) else { return [] }
    var calendar = person.calendar
    calendar.timeZone = zone
    let night = Night(containing: noon, in: calendar)
    let evening = night.date(at: TimeOfDay(21, 0), in: calendar) ?? noon
    var things: [(at: Date, thing: Thing)] = [
      (evening, .phone(.opened)), (evening + 60, usual(23 * 60, 7 * 60)),
    ]
    let out = near(evening.addingTimeInterval(5 * 3600), 180)
    let back = near(out.addingTimeInterval(4 * 3600), 180)
    things.append((out, .phone(.moved(dice.pick(Self.away)))))
    things.append((max(back, out + 60), .phone(.moved(home))))
    for _ in 0..<(4 + dice.roll(5)) {
      things.append((near(evening.addingTimeInterval(6 * 3600), 420), .phone(.opened)))
    }
    for _ in 0..<dice.roll(4) {
      things.append((near(evening.addingTimeInterval(6 * 3600), 360), tap()))
    }
    things.append((evening.addingTimeInterval(16 * 3600), .phone(.opened)))
    return things
  }

  /// The clock is set days ahead, the phone is used there for a while, and it's put right. The next
  /// usual lock comes, and that night is written down.
  private mutating func clockAhead(_ noon: Date) async {
    var calendar = person.calendar
    guard let zone = TimeZone(identifier: home) else { return }
    calendar.timeZone = zone
    let day = Night(containing: noon, in: calendar)
    guard let start = day.date(at: TimeOfDay(12, 0), in: calendar) else { return }
    await run([(start, .phone(.opened)), (start + 60, usual(23 * 60, 7 * 60))])
    let jump = Double(2 + dice.roll(19)) * 86_400
    phone.setClock(by: jump, at: start + 120)
    var at = start + 180
    for _ in 0..<(3 + dice.roll(6)) {
      at = near(at.addingTimeInterval(4 * 3600), 230)
      at = max(at, start + 180)
      await run([(at, .phone(.opened))])
      if dice.chance(300) {
        await run([
          (at + 30, .ask(dice.pick([.lockNow(from: .app), .unlock(.fiveMinutes), .imUp])))
        ])
      }
    }
    let real = Night(containing: at + 60, in: calendar)
    let locks = real.date(at: TimeOfDay(23, 0), in: calendar)
    let opens = real.date(at: TimeOfDay(7, 0), in: calendar)
    let isNight = locks.map { $0 <= at + 60 } ?? false && opens.map { $0 > at + 60 } ?? false
    phone.putClockRight(at: at + 60, opens: isNight ? opens : nil)
    await run([(at + 120, .phone(.opened))])
    // The first evening that's wholly after all that.
    let night = Night(containing: at + 86_400, in: calendar)
    guard let evening = night.date(at: TimeOfDay(23, 30), in: calendar),
      let morning = night.date(at: TimeOfDay(8, 0), in: calendar)
    else { return }
    await run([(evening, .phone(.opened))])
    let status = phone.status(at: evening)
    var isOff = status.tonight != nil || status.state.isPausedOrAway
    // The app couldn't open just then, and they took the way out.
    if case .unlocked(.urgent, _) = status.state { isOff = true }
    phone.expect(
      status.isLocked || isOff, "no lock after the clock was put right", "\(status.state)")
    await run([(morning, .phone(.opened))])
    phone.expect(
      isOff || phone.nights().contains { $0.night == night },
      "a night not written down after the clock was put right", "\(night)")
  }

  private mutating func run(_ things: [(at: Date, thing: Thing)]) async {
    for one in things.sorted(by: { $0.at < $1.at }) {
      switch one.thing {
      case .phone(let event):
        phone.happened(event, at: one.at, calendar: person.calendar)
      case .ask(let command): _ = await phone.send(command, at: one.at)
      }
      _ = phone.status(at: one.at)
    }
  }
}

extension LockState {
  fileprivate var isPausedOrAway: Bool {
    switch self {
    case .paused, .away, .skipped: true
    default: false
    }
  }
}
