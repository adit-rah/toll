import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// The nights an hour comes twice, or not at all, on an iPhone that's given times on the wall.
struct ClocksChangeTests {
  struct Change: CustomTestStringConvertible, Sendable {
    let zone: String
    /// A day before the change, in 2025. No government can still move that one.
    let month: Int
    let day: Int
    var testDescription: String { "\(zone) \(month)-\(day)" }

    func moment() throws -> Date {
      let zone = try #require(TimeZone(identifier: zone))
      var plain = Calendar(identifier: .gregorian)
      plain.timeZone = zone
      let before = try #require(
        plain.date(from: DateComponents(year: 2025, month: month, day: day, hour: 12)))
      let at = try #require(zone.nextDaylightSavingTimeTransition(after: before))
      try #require(at.timeIntervalSince(before) < 2 * 86_400)
      return at
    }
  }

  /// At 2 am by an hour, by half an hour, and at midnight.
  static let back = [
    Change(zone: "America/Los_Angeles", month: 11, day: 1),
    Change(zone: "Australia/Lord_Howe", month: 4, day: 5),
    Change(zone: "America/Santiago", month: 4, day: 5),
    Change(zone: "America/Havana", month: 11, day: 1),
  ]
  static let forward = [
    Change(zone: "America/Los_Angeles", month: 3, day: 8),
    Change(zone: "Australia/Lord_Howe", month: 10, day: 4),
    Change(zone: "America/Santiago", month: 9, day: 6),
    Change(zone: "America/Havana", month: 3, day: 8),
  ]

  func phone(of lived: Lived) throws -> MadeUpIPhone { try #require(lived.phone as? MadeUpIPhone) }

  /// Someone with these times, the afternoon before.
  func setUp(_ change: Change, _ hours: UsualHours.Hours, second: Bool) throws -> Lived {
    let lived = Lived(change.zone, onIPhone: true)
    try phone(of: lived).meansTheSecond = second
    lived.now = try change.moment() - 12 * 3600
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: hours)))
    return lived
  }

  /// In use, with what must always hold checked now and then: what these look for stays wrong.
  func use(_ lived: Lived, to end: Date, _ what: String) {
    while lived.now < end {
      lived.use(to: min(end, lived.now + 600))
      if let wrong = lived.broken() {
        Issue.record("\(what), \(lived.now): \(wrong)")
        return
      }
    }
  }

  static let minutes = stride(from: -90, through: 120, by: 30)

  /// The wall says the time of the unlock twice, or never.
  @Test(arguments: back + forward, [false, true])
  func anUnlockAroundTheChange(change: Change, second: Bool) throws {
    let at = try change.moment()
    for minutes in Self.minutes {
      let lived = Lived(change.zone)
      let time = try #require(TimeOfDay(at + Double(minutes) * 60, in: lived.calendar))
      let person = try setUp(change, .init(lock: time.adding(-300), unlock: time), second: second)
      use(person, to: at - 2 * 3600, "\(time)")
      let end = try #require(person.status.span?.unlock)
      #expect(person.isShut)
      use(person, to: end - 60, "\(time)")
      #expect(person.isShut, "\(time) opened early")
      person.use(to: end)
      #expect(!person.isShut, "\(time) stayed shut")
      use(person, to: end + 3 * 3600, "\(time)")
      #expect(!person.isShut)
    }
  }

  @Test(arguments: back + forward, [false, true])
  func aLockAroundTheChange(change: Change, second: Bool) throws {
    let at = try change.moment()
    for minutes in Self.minutes {
      let lived = Lived(change.zone)
      let time = try #require(TimeOfDay(at + Double(minutes) * 60, in: lived.calendar))
      let person = try setUp(change, .init(lock: time, unlock: time.adding(420)), second: second)
      let span = try #require(person.status.span)
      use(person, to: span.lock - 60, "\(time)")
      #expect(!person.isShut)
      person.use(to: span.lock)
      #expect(person.isShut, "\(time) didn't lock")
      use(person, to: span.unlock - 60, "\(time)")
      #expect(person.isShut)
      person.use(to: span.unlock)
      #expect(!person.isShut)
    }
  }

  /// The night's own timer means the second of the two, so it isn't heard at the first.
  @Test(arguments: back) func aLockTimeSaidTwiceHasATimerOfItsOwn(change: Change) throws {
    let at = try change.moment()
    let time = try #require(TimeOfDay(at - 1200, in: Lived(change.zone).calendar))
    let person = try setUp(change, .init(lock: time, unlock: time.adding(420)), second: true)
    let lock = try #require(person.status.span?.lock)
    #expect(
      person.phone.timers.values.contains {
        $0.timer.name.hasPrefix("tonight.") && $0.timer.starts(at: lock, in: person.calendar)
      })
  }

  @Test(arguments: back + forward, [false, true])
  func fiveMinutesAroundTheChange(change: Change, second: Bool) throws {
    let at = try change.moment()
    let lived = Lived(change.zone)
    let time = try #require(TimeOfDay(at - 4 * 3600, in: lived.calendar))
    for minutes in stride(from: -65, through: 65, by: 10) {
      let person = try setUp(change, .init(lock: time, unlock: time.adding(600)), second: second)
      let asked = at + Double(minutes) * 60
      use(person, to: asked, "\(minutes)")
      #expect(person.send(.unlock(.fiveMinutes))?.refusal == nil, "\(minutes)")
      person.use(to: asked + 60)
      #expect(!person.isShut, "\(minutes) didn't open")
      use(person, to: asked + 300, "\(minutes)")
      #expect(!person.isShut)
      person.use(to: asked + 360)
      #expect(person.isShut, "\(minutes) stayed open")
      #expect(person.send(.unlock(.urgent))?.refusal == nil && !person.isShut)
      use(person, to: asked + 600, "urgent, \(minutes)")
      #expect(!person.isShut)
      person.use(to: asked + 660)
      #expect(person.isShut, "urgent, \(minutes) stayed open")
    }
  }

  @Test(arguments: back + forward, [false, true])
  func laterAroundTheChange(change: Change, second: Bool) throws {
    let at = try change.moment()
    let lived = Lived(change.zone)
    let time = try #require(TimeOfDay(at - 5400, in: lived.calendar))
    for minutes in stride(from: -80, through: 30, by: 10) {
      let person = try setUp(change, .init(lock: time, unlock: time.adding(480)), second: second)
      let later = at + Double(minutes) * 60
      #expect(person.send(.lockLater(later))?.refusal == nil)
      use(person, to: later - 60, "\(minutes)")
      #expect(!person.isShut, "\(minutes) locked early")
      person.use(to: later)
      #expect(person.isShut, "\(minutes) didn't lock")
      let end = try #require(person.status.span?.unlock)
      use(person, to: end - 60, "\(minutes)")
      person.use(to: end)
      #expect(!person.isShut)
    }
  }

  /// Locked somewhere else, and in the plane, off or in use, when the clocks change where they land.
  @Test(arguments: back + forward, [false, true])
  func aFlightIntoTheChange(change: Change, isOff: Bool) throws {
    let at = try change.moment()
    for minutes in Self.minutes {
      let end = at + Double(minutes) * 60
      let from = Lived("Asia/Tokyo")
      let time = try #require(TimeOfDay(end, in: from.calendar))
      for lands in [-3.0, 0.25] {
        let lived = Lived("Asia/Tokyo", onIPhone: true)
        try phone(of: lived).meansTheSecond = minutes % 60 == 0
        lived.now = end - 8 * 3600
        lived.begin()
        lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
        lived.send(.setUsual(UsualHours(every: .init(lock: time.adding(-420), unlock: time))))
        lived.use(to: end - 6 * 3600)
        #expect(lived.isShut)
        let landed = min(at + lands * 3600, end - 300)
        if isOff { lived.skip(to: landed) } else { lived.use(to: landed) }
        lived.calendar.timeZone = try #require(TimeZone(identifier: change.zone))
        lived.ask(nil)
        use(lived, to: end - 60, "\(minutes) from \(lands)")
        #expect(lived.isShut, "\(minutes) opened early")
        lived.use(to: end)
        #expect(!lived.isShut, "\(minutes) stayed shut")
      }
    }
  }

  /// The call that locks again is lost. The next comes when the clock says a time only once.
  @Test(arguments: back) func aLostRelockIsMadeUpFor(change: Change) throws {
    let at = try change.moment()
    let lived = Lived(change.zone)
    let time = try #require(TimeOfDay(at - 4 * 3600, in: lived.calendar))
    let person = try setUp(change, .init(lock: time, unlock: time.adding(600)), second: false)
    person.use(to: at + 300)
    person.send(.unlock(.urgent))
    person.use(to: at + 540)
    for _ in 0..<2 {
      person.now += 60
      _ = try phone(of: person).calls(at: person.now)
    }
    #expect(!person.isShut)
    person.use(to: at + 3600 + 900)
    #expect(person.isShut)
  }

  /// Every call that comes on time is lost. Another comes as soon as on any other night.
  @Test(arguments: back) func aLostCallIsMadeUpFor(change: Change) throws {
    let at = try change.moment()
    let lived = Lived(change.zone)
    let time = try #require(TimeOfDay(at - 1200, in: lived.calendar))
    let person = try setUp(change, .init(lock: time.adding(-300), unlock: time), second: false)
    person.use(to: at - 7200)
    let end = try #require(person.status.span?.unlock)
    let phone = try phone(of: person)
    while person.now < end + 60 {
      person.now += 60
      _ = phone.calls(at: person.now)
    }
    #expect(person.isShut)
    person.use(to: end + LockNumbers.endCheck)
    #expect(!person.isShut)
  }

  /// An iPhone update can bring new rules for the place they're in, while apps are locked. To the lock
  /// that's the same place with another clock.
  @Test(arguments: ["Atlantic/Azores", "Africa/Lagos"], [false, true])
  func theRulesOfTheirOwnPlaceChange(new: String, isUnlocked: Bool) throws {
    let lived = Lived("Atlantic/Reykjavik", onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))))
    lived.use(to: try lived.date(8, 2))
    if isUnlocked { lived.send(.unlock(.urgent)) }
    let again = lived.now + 300
    let before = Set(lived.phone.timers.keys)

    lived.calendar.timeZone = try #require(TimeZone(identifier: new))
    try lived.edit { $0["zone"] = new }
    // They chose 7 am, and that's another moment now.
    let end = try lived.date(8, 7)
    lived.ask(nil)
    #expect(Set(lived.phone.timers.keys) != before)
    lived.use(to: again - 60)
    #expect(lived.isShut != isUnlocked)
    use(lived, to: again, new)
    #expect(lived.isShut)
    use(lived, to: end - 60, new)
    #expect(lived.isShut)
    use(lived, to: end, new)
    #expect(!lived.isShut)
    // And the next night is at 11 pm on the new clock.
    let next = try lived.date(8, 23)
    use(lived, to: next - 60, new)
    #expect(!lived.isShut)
    use(lived, to: next, new)
    #expect(lived.isShut)
  }

  @Test func onlyWhatIsSaidTwiceCounts() throws {
    let zone = try #require(TimeZone(identifier: "Australia/Lord_Howe"))
    let at = try Self.back[1].moment()
    #expect(!zone.saysTwice(at - 1801) && zone.saysTwice(at - 1800))
    #expect(zone.saysTwice(at + 1799) && !zone.saysTwice(at + 1800))
    let forward = try Self.forward[1].moment()
    #expect(!zone.saysTwice(forward - 1) && !zone.saysTwice(forward))
  }
}
