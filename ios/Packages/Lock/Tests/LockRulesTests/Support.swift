import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// A phone with a lock on it, and a clock a test can move.
final class Lived {
  let phone: FakePhone
  var now: Date { didSet { phone.now = now } }
  var calendar: Calendar {
    get { phone.calendar }
    set { phone.calendar = newValue }
  }

  /// A made-up life has its own, so it can be lived again to the letter.
  var ids: Dice?
  func newID() -> UUID {
    guard let next = ids?.next() else { return UUID() }
    return UUID(uuidString: String(format: "%08X-0000-0000-0000-000000000000", next >> 32))
      ?? UUID()
  }

  init(copying other: Lived) {
    phone = other.phone.copy()
    now = other.now
    ids = other.ids
  }

  /// `IPHONE=1` runs every test over Apple's own kind of calls and real files instead.
  static let onIPhone = ProcessInfo.processInfo.environment["IPHONE"] != nil

  init(
    _ zone: String = "America/Toronto", _ calendar: Calendar.Identifier = .gregorian,
    onIPhone: Bool = Lived.onIPhone
  ) {
    var calendar = Calendar(identifier: calendar)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    phone = onIPhone ? MadeUpIPhone(calendar) : FakePhone(calendar)
    now = Date(timeIntervalSince1970: 1_765_000_000)
  }

  /// 11:10 pm to 7:00 am, set up at 2 pm on Monday, December 7, 2026.
  static func setUp(
    lock: TimeOfDay = .init(23, 10), unlock: TimeOfDay = .init(7),
    zone: String = "America/Toronto"
  ) throws -> Lived {
    let lived = Lived(zone)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: lock, unlock: unlock))))
    return lived
  }

  /// As the app asks: the answer comes before every timer is set, and a look follows it.
  var answersFirst = false
  /// That look is still to come.
  var isUnfinished = false
  var run: LockRun<FakePhone> { LockRun(phone, in: calendar, answersFirst: answersFirst) }

  /// The app has nothing to begin with.
  func begin() {
    run.begin(with: LockStart(usual: nil, apps: AppChoice()), id: UUID(), at: now)
  }

  @discardableResult
  func ask(_ ask: LockCommand?, _ wake: LockWake = .app) -> LockAnswer? {
    let result = run.wake(wake, ask, id: newID(), at: now)
    isUnfinished = result?.isUnfinished ?? false
    return result?.answer
  }
  @discardableResult
  func send(_ command: LockCommand, _ wake: LockWake = .app) -> LockAnswer? {
    ask(command, wake)
  }

  /// The phone lies unused until then, and nothing is heard.
  func skip(to date: Date) { now = date }

  /// In use from now until then: every timer is heard on the minute.
  func use(to date: Date) {
    while now < date {
      now = min(date, now + 60)
      hear()
    }
  }
  func hear() {
    // One call can set timers that are heard at once, and that has to come to rest.
    for _ in 0..<10 {
      let calls = phone.calls(at: now)
      if calls.isEmpty { return }
      for call in calls { run.wake(call, id: newID(), at: now) }
    }
    Issue.record("the timers never came to rest at \(now): \(phone.timers.keys)")
  }

  func date(
    _ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12, year: Int = 2026, second: Int = 0
  ) throws
    -> Date
  {
    var plain = Calendar(identifier: .gregorian)
    plain.timeZone = calendar.timeZone
    return try #require(
      plain.date(
        from: DateComponents(
          year: year, month: month, day: day, hour: hour, minute: minute, second: second)))
  }

  func go(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12) throws {
    now = try date(day, hour, minute, month: month)
  }
  /// The phone is picked up then, having lain unused.
  func pickUp(_ day: Int, _ hour: Int, _ minute: Int = 0) throws {
    try go(day, hour, minute)
    hear()
  }

  var book: LockBook {
    switch phone.read() {
    case .book(let book, _): book
    case .newer(let book, let mine): mine ?? book
    case .none(_, hadOne: true): .afterLoss
    default: LockBook()
    }
  }
  /// Changes the saved file by hand.
  func edit(_ change: (inout [String: Any]) -> Void) throws {
    let data = try #require(phone.data)
    var all = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    change(&all)
    phone.data = try JSONSerialization.data(withJSONObject: all)
  }
  /// What any page would show, with the phone asked too.
  var status: LockStatus { run.status(at: now) }
  var isShut: Bool { phone.isShut() || phone.oldShut }
}

extension LockAnswer {
  var refusal: Refusal? { if case .refused(let refusal, _) = self { refusal } else { nil } }
  var isFromMorning: Bool { if case .fromMorning = self { true } else { false } }
}

extension Night {
  static func dec(_ day: Int) -> Night { Night(year: 2026, month: 12, day: day) }
}
