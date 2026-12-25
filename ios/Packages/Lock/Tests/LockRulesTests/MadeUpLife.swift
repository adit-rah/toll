import Foundation
import Promises
import StandIns

@testable import LockRules

/// One made-up person's days with their phone. The same number always lives the same life.
struct MadeUpLife {
  static let places = [
    "America/Toronto", "Europe/London", "Asia/Tokyo", "Australia/Lord_Howe", "America/Los_Angeles",
    "Asia/Kathmandu", "America/Santiago",
  ]

  static let mayEnd: [LockAsk] = [.command(.imUp), .command(.undo), .endEarlyLock]

  let person: Person
  let lived: Lived
  var dice: Dice
  private var story: [Told] = []
  /// Calls iPhone hasn't made yet, on a phone that's late with them.
  private var late: [(at: Double, call: LockWake)] = []
  var wrong: String?
  /// How this phone misbehaves, in calls of a hundred.
  let loses: Int
  let refuses: Int
  let stops: Int
  private let home = SavedPlace(
    id: UUID(), name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)
  private(set) var tally = Tally(lives: 1)

  private enum Told {
    case look(LockAsk?, LockWake, LockAnswer?, LockBook.Shield, LockState, Date, stopped: Bool)
    case happened(String)
  }
  /// The last things that happened, newest last.
  var told: String {
    story.suffix(14).map { one in
      switch one {
      case .happened(let what): what
      case .look(let ask, let wake, let answer, let shield, let state, let now, let stopped):
        "\(now.ISO8601Format()) \(wake) \(ask.map { "\($0)".prefix(120) } ?? "") -> "
          + "\(answer?.refusal.map { "\($0)" } ?? "") \(shield) \(state)\(stopped ? " STOPPED" : "")"
      }
    }.joined(separator: "\n")
  }
  /// The end of the lock that's on, as it was first said, by the seconds nobody can change.
  private var promised: Double?
  private var realSeconds = 0.0

  init(_ number: Int, onIPhone: Bool = Lived.onIPhone) throws {
    var dice = Dice(seed: UInt64(number))
    person = People.all[number % People.all.count]
    // Half of all lives have a phone that does as Apple says. The others have a bad one.
    let isGood = number % 2 == 0
    loses = isGood ? 0 : Int.random(in: 0...20, using: &dice)
    refuses = isGood ? 0 : Int.random(in: 0...10, using: &dice)
    stops = isGood ? 0 : Int.random(in: 0...5, using: &dice)
    lived = Lived(
      person.timeZone, number % 50 == 7 ? .buddhist : .gregorian, onIPhone: onIPhone)
    lived.phone.readsFromDisk = 50
    try lived.go(1 + number % 28, 15, month: 1 + number % 12)
    lived.phone.ticks = Ticks(boot: "0", seconds: 0)
    self.dice = dice
    // A third had the lock before this one, and the new version arrives at some moment of their day.
    if number % 3 == 1 {
      lived.now += Double(Int.random(in: 0..<1440, using: &self.dice)) * 60
      try begin(paused: chance(20))
      return
    }
    lived.ask(.choose(AppChoice(data: Data([1]), count: 5)))
    lived.send(.savePlace(home))
    lived.send(.setUsual(hours(moved: 0)))
    if chance(20) { lived.send(.setRules(NightRules(unlocksAWeek: 3, onlyAtHome: true))) }
  }

  private mutating func begin(paused: Bool) throws {
    let hours = hours(moved: 0)
    var start = LockStart(.init(usual: hours, apps: AppChoice(data: Data([1]), count: 5)))
    let night = Night(containing: lived.now, in: lived.calendar)
    for night in [night, night.adding(-1, in: lived.calendar)] {
      let own = hours.byWeekday[night.weekday(in: lived.calendar)]
      let span = own.flatMap { night.span(lock: $0.lock, unlock: $0.unlock, in: lived.calendar) }
      if let span, span.contains(lived.now), span.seconds <= LockNumbers.longest {
        start.night = .init(night: night, span: span)
        promised = span.unlock.timeIntervalSince(lived.now)
      }
    }
    if paused { start.paused = .init(from: lived.now, until: nil) }
    lived.phone.saved = .earlier
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    wrong = lived.broken()
  }

  private mutating func chance(_ percent: Int) -> Bool {
    Int.random(in: 0..<100, using: &dice) < percent
  }

  private func hours(moved minutes: Int) -> UsualHours {
    let lock = person.asleep.adding(-30 + minutes).rounded(to: 10)
    return UsualHours(
      weeknights: .init(lock: lock, unlock: person.awake),
      weekend: .init(
        lock: lock.adding(person.weekendLater), unlock: person.awake.adding(person.weekendLater)))
  }

  mutating func live(nights: Int) throws {
    let end = lived.now + Double(nights) * 86_400
    while lived.now < end, wrong == nil {
      // Unused for anything from a minute to most of a day.
      let long = chance(5)
      let gap = Double(
        long ? .random(in: 200...1300, using: &dice) : Int.random(in: 1...300, using: &dice))
      pass(gap * 60 + Double(Int.random(in: 0..<60, using: &dice)))
      if chance(2) { somethingHappens() }
      if lived.phone.access == .off, chance(20) {
        lived.phone.access = .allowed
        // They're told that these have to be chosen again.
        look(.choose(AppChoice(data: Data([3]), count: 5)), .app)
      }
      for _ in 0..<Int.random(in: 1...4, using: &dice) where wrong == nil {
        hear()
        if chance(35) { press() }
        pass(chance(50) ? 60 : Double(Int.random(in: 1...150, using: &dice)))
        hear()
      }
      // Opened now and then, whatever else. After that nothing may be left wrong.
      if chance(30) { look(nil, .app) }
    }
  }

  private mutating func pass(_ seconds: Double) {
    lived.now += seconds
    realSeconds += seconds
    lived.phone.ticks?.seconds += seconds
  }

  /// Whatever iPhone has to say now, unless this one loses it.
  private mutating func hear() {
    for _ in 0..<10 where wrong == nil {
      let calls = lived.phone.calls(at: lived.now)
      if calls.isEmpty { return }
      for call in calls {
        switch Int.random(in: 0..<100, using: &dice) {
        case 0..<loses: break
        case loses..<(2 * loses):
          late.append((realSeconds + Double(Int.random(in: 5...3000, using: &dice)), call))
        case (100 - loses)...:
          look(nil, call)
          look(nil, call)
        default: look(nil, call)
        }
      }
    }
    let due = late.filter { $0.at <= realSeconds }
    late.removeAll { $0.at <= realSeconds }
    for one in due where wrong == nil { look(nil, one.call) }
  }

  private mutating func look(_ ask: LockAsk?, _ wake: LockWake) {
    lived.phone.refuses = { [refuses, realSeconds] timer in
      // The same timer gets the same answer for an hour, then may be taken.
      let seed = timer.name.utf8.reduce(UInt64(realSeconds / 3600)) { $0 &* 31 &+ UInt64($1) }
      var dice = Dice(seed: seed)
      return Int.random(in: 0..<100, using: &dice) < refuses
    }
    lived.phone.steps = chance(stops) ? Int.random(in: 0..<20, using: &dice) : nil
    let wasPromised = promised
    let was = lived.book.night
    let answer = lived.ask(ask, wake)
    let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
    lived.phone.steps = nil
    let book = lived.book
    let on = book.night
    count(book, wasStopped)
    story.append(
      .look(
        ask, wake, answer, lived.phone.shield, lived.status.state, lived.now, stopped: wasStopped))
    if story.count > 200 { story.removeFirst(150) }
    // A program that was stopped halfway is put right by the next look, so that one is judged.
    if wasStopped {
      if let ask, Self.mayEnd.contains(ask) { promised = nil }
      return
    }
    wrong = lived.broken()
    if wrong == nil { wrong = brokenPromise(wasPromised, ask, answer) }
    if wrong == nil, let on, was == nil,
      let own = lived.book.usualSpan(on.night, in: lived.calendar),
      own.lock.timeIntervalSince(on.span.lock) > 6 * 3600
    {
      wrong = "over 6 hours early"
    }
  }

  /// A lock that's on keeps the end it was given: never later, and never sooner but by getting up,
  /// undoing, ending an early lock or deleting everything.
  private mutating func brokenPromise(_ was: Double?, _ ask: LockAsk?, _ answer: LockAnswer?)
    -> String?
  {
    let end = lived.book.night.map { realSeconds + $0.span.unlock.timeIntervalSince(lived.now) }
    promised = end
    guard let was else { return nil }
    if let end, abs(end - was) > 61, realSeconds < was { return "the end moved by \(end - was)" }
    if end == nil, realSeconds < was - 61 {
      let isEnding = story.suffix(12).contains {
        if case .look(.endEarlyLock, _, _, _, _, _, _) = $0 { true } else { false }
      }
      if let ask, Self.mayEnd.contains(ask), answer?.refusal == nil { return nil }
      // The clock was set, and iPhone took no timer for the end it now has, so it opened.
      if lived.book.timers.refused.contains(where: { $0.hasPrefix("end.") }) { return nil }
      return isEnding ? nil : "ended \(was - realSeconds) seconds early"
    }
    return nil
  }

  private var counted: Night?

  private mutating func count(_ book: LockBook, _ wasStopped: Bool) {
    tally.looks += 1
    tally.stopped += wasStopped ? 1 : 0
    tally.refused += book.timers.refused.isEmpty ? 0 : 1
    tally.most = lived.phone.most
    for night in book.nights where counted.map({ $0 < night.night }) ?? true {
      counted = night.night
      tally.nights += 1
      tally.locked += night.locked ? 1 : 0
      tally.unlocks += night.unlocks + night.urgent
    }
  }

  private mutating func press() {
    let now = lived.now
    let next = lived.status.span ?? Span(lock: now + 3600, unlock: now + 36_000)
    let minutes = Double(Int.random(in: -90...90, using: &dice)) * 60
    let asks: [LockAsk] = [
      .command(.lockNow(from: .app)), .command(.lockNow(from: .widget)), .command(.undo),
      .command(.lockLater(next.lock + minutes)),
      .command(.turnIn(next.lock + minutes, with: home.id)),
      .command(.tonight(Span(lock: next.lock + minutes, unlock: next.unlock - 1800))),
      .command(.skipTonight), .command(.useUsualTonight), .command(.unlock(.urgent)),
      .command(.unlock(.fiveMinutes)), .command(.unlock(.fiveMinutes)), .command(.keepLocked),
      .command(.lockAgain), .command(.imUp), .command(.resume), .command(.resume),
      .command(.pause(.chosen, until: now + 90_000 + minutes)),
      .command(.setUsual(hours(moved: Int(minutes / 300) * 5))), .endEarlyLock,
      .choose(AppChoice(data: Data([2]), count: 4)),
      .command(.saveDaytime(daytime())), .command(.skipDaytimeToday(home.id)),
      .command(.deleteDaytime(home.id)),
      .choose(AppChoice(data: Data([9]), count: 1), for: home.id),
    ]
    look(asks.randomElement(using: &dice), chance(50) ? .app : .tap)
  }

  private mutating func daytime() -> DaytimeLock {
    let from = TimeOfDay(minutes: 10 * Int.random(in: 0..<144, using: &dice))
    return DaytimeLock(
      id: home.id, name: "", weekdays: [2, 3, 4, 5, 6], from: from,
      to: from.adding(Int.random(in: 15...300, using: &dice)),
      place: chance(30) ? home.id : nil)
  }

  private mutating func somethingHappens() {
    switch Int.random(in: 0..<6, using: &dice) {
    case 0:
      let zone = Self.places.randomElement(using: &dice) ?? "GMT"
      lived.calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
      story.append(.happened("flies to \(zone)"))
    case 1:
      lived.phone.ticks = Ticks(boot: "\(realSeconds)", seconds: 0)
      story.append(.happened("restarts"))
      // Until it's unlocked once, no file can be read.
      if lived.phone.saved == .book, chance(50) {
        lived.phone.saved = .unreadable
        for call in lived.phone.calls(at: lived.now) {
          lived.run.wake(call, id: UUID(), at: lived.now)
        }
        lived.phone.saved = .book
      }
    case 2:
      let by = Double(Int.random(in: -600...600, using: &dice)) * 60
      lived.now += by
      story.append(.happened("sets the clock by \(by)"))
    case 3:
      lived.phone.access = lived.phone.access == .allowed ? .off : .allowed
      story.append(.happened("access is \(lived.phone.access)"))
    case 4:
      lived.phone.timers = [:]
      late = []
      story.append(.happened("iPhone drops every timer"))
    default:
      let isInside = chance(60)
      lived.phone.places = [home.id: isInside]
      look(nil, .place)
      lived.phone.places = [:]
    }
  }
}
