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

  static let mayEnd: [LockCommand] = [.imUp, .undo(from: .app), .endEarlyLock]

  /// Set for a life around a night the clocks change.
  let around: AroundAChange?
  let person: Person
  let lived: Lived
  var dice: Dice
  /// Its own dice, so the other lives go on as they always did.
  var disk: Dice
  var hasBadDisk: Bool { number % 4 == 3 }
  /// And its own for the lives that make plans for an evening.
  var plans: Dice
  /// And for when the app ends right after an answer.
  var ends: Dice
  /// And for the quarter who notice that their clock is wrong. None of the lives that are kept is one.
  private var clocks: Dice
  private var putsRight: Bool { 2...3 ~= number % 8 }
  /// How far the clock is from what it would be if nobody had set it.
  var setBy = 0.0
  var makesPlans: Bool { Self.makesPlans(number) }
  var free: Free?
  private let number: Int
  var story: [Told] = []
  /// Calls iPhone hasn't made yet, on a phone that's late with them.
  var late: [(at: Double, call: LockWake)] = []
  var wrong: String?
  /// To the last thing they asked. Nil when the program was stopped.
  var lastAnswer: LockAnswer?
  /// Asks what every command would do before it's sent, and now and then what locks next.
  var asksFirst = false
  /// How this phone misbehaves, in calls of a hundred.
  let loses: Int
  let refuses: Int
  let stops: Int
  let home = SavedPlace(
    id: UUID(), name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)
  let more = (UUID(), UUID())
  var tally = Tally(lives: 1)

  enum Told {
    case look(LockCommand?, LockWake, LockAnswer?, FakePhone.Shield, LockState, Date, stopped: Bool)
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
  var promised: Double?
  var unseen = Unseen()
  var lastLook = Date.distantPast
  var realSeconds = 0.0

  init(_ number: Int, onIPhone: Bool = Lived.onIPhone, clocksChange: Bool = false) throws {
    around = clocksChange ? AroundAChange(number) : nil
    var dice = Dice(seed: UInt64(number))
    disk = Dice(seed: UInt64(number) &* 977 &+ 3)
    plans = Dice(seed: UInt64(number) &* 613 &+ 5)
    ends = Dice(seed: UInt64(number) &* 419 &+ 9)
    clocks = Dice(seed: UInt64(number) &* 739 &+ 11)
    self.number = number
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
    if let around { try around.begin(lived) }
    lived.phone.ticks = Ticks(boot: "0", seconds: 0)
    self.dice = dice
    lived.ids = Dice(seed: UInt64(number) &* 31 &+ 7)
    // A third had the lock before this one, and the new version arrives at some moment of their day.
    if number % 3 == 1 {
      lived.now += Double(Int.random(in: 0..<1440, using: &self.dice)) * 60
      try begin(paused: chance(20))
      return
    }
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 5)))
    lived.send(.savePlace(home))
    lived.send(.setUsual(hours(moved: 0)))
    if chance(20) { lived.send(.setRules(NightRules(unlocksAWeek: 3, onlyAtHome: true))) }
  }

  private mutating func begin(paused: Bool) throws {
    let start = LockStart(
      usual: hours(moved: 0), apps: AppChoice(data: Data([1]), count: 5), isPaused: paused)
    lived.phone.saved = .earlier
    lived.run.begin(with: start, id: lived.newID(), at: lived.now)
    wrong = lived.isShut ? "an update locked apps in the middle of a night" : lived.broken()
  }

  mutating func chance(_ percent: Int) -> Bool {
    Int.random(in: 0..<100, using: &dice) < percent
  }

  func hours(moved minutes: Int) -> UsualHours {
    let lock = person.asleep.adding(-30 + minutes).rounded(to: 10)
    if let near = around?.hours(lock: lock, unlock: person.awake, moved: minutes) { return near }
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
      if chance(around == nil ? 2 : 8) { somethingHappens() }
      if putsRight, setBy != 0, Int.random(in: 0..<8, using: &clocks) == 0 {
        setsTheClock(by: -setBy)
      }
      theDiskFails()
      maybeMakePlans()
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
      if chance(30), wrong == nil {
        look(nil, .app)
        if hasBadDisk, wrong == nil { setUpAgain() }
      }
    }
  }

  mutating func pass(_ seconds: Double) {
    lived.now += seconds
    realSeconds += seconds
    lived.phone.ticks?.seconds += seconds
    // Nothing woke the lock, and what's in the file still has to be true.
    if wrong == nil { wrong = lived.wrongAnswer(held) }
  }

  /// The widget may go on showing what it read, so on a phone that does as Apple says a timer's call
  /// changes nothing before its time either. One that comes seconds early is a call for that time.
  private mutating func hold(_ ask: LockCommand?, _ wake: LockWake) {
    if number % 2 == 0, ask == nil, wake.isTimer, let held, held.isGood(lived),
      lived.now < held.trueUntil - LockNumbers.justBefore
    {
      wrong = lived.wrongAnswer(held)
    } else {
      held = lived.phone.answer
    }
    if held == nil { held = lived.phone.answer }
  }

  /// Whatever iPhone has to say now, unless this one loses it.
  mutating func hear() {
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

  mutating func look(_ ask: LockCommand?, _ wake: LockWake) {
    lived.phone.refuses = { [refuses, realSeconds] timer in
      // The same timer gets the same answer for an hour, then may be taken.
      let seed = timer.name.utf8.reduce(UInt64(realSeconds / 3600)) { $0 &* 31 &+ UInt64($1) }
      var dice = Dice(seed: seed)
      return Int.random(in: 0..<100, using: &dice) < refuses
    }
    lived.phone.steps = chance(stops) ? Int.random(in: 0..<20, using: &dice) : nil
    let wasPromised = promised
    let hidden = hiddenByARestart()
    let was = lived.book.night
    let said = saidBefore(ask)
    let found = lived.phone.answer
    lived.answersFirst = number % 4 >= 2 && wake == .app
    let answer = lived.ask(ask, wake)
    lived.answersFirst = false
    let isUnfinished = lived.isUnfinished
    let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
    lived.phone.steps = nil
    let book = lived.book
    let on = book.night
    count(book, wasStopped)
    story.append(
      .look(
        ask, wake, answer, lived.phone.shield, lived.status.state, lived.now, stopped: wasStopped))
    if ask != nil { lastAnswer = wasStopped ? nil : answer }
    if story.count > 200 { story.removeFirst(150) }
    // A program that was stopped halfway is put right by the next look, so that one is judged.
    if wasStopped {
      unseen.wasStopped = true
      // It may have been carried out, or not, so their plans say nothing any more.
      if ask != nil { free?.isUnsure = true }
      // Something happened to the file, and the program stopped before it could take the old one away.
      if held != nil || lived.phone.answer != found { held = lived.phone.answer }
      if let ask, Self.mayEnd.contains(ask) { promised = nil }
      return
    }
    unseen = Unseen()
    lastLook = lived.now
    wrong = wrong ?? lived.broken()
    if let said, said != answer { wrong = wrong ?? "said \(said), did \(answer as Any)" }
    if wrong == nil { hold(ask, wake) }
    // Getting up ends the night. A daytime lock that has begun goes on, and "It's urgent" opens it.
    let isStillOn = ask == .imUp && !lived.book.daytimeOn.isEmpty
    if wrong == nil, let ask, ask.isWayOut, answer?.refusal == nil, lived.isShut, !isStillOn {
      wrong = "\(ask) didn't open"
    }
    // What was written down is behind until there's room again.
    guard lived.phone.canWrite else {
      promised = nil
      return
    }
    if wrong == nil { wrong = brokenPromise(wasPromised, ask, answer, hidden, was) }
    judgePlans(ask)
    if isUnfinished { answered(ask) }
    if wrong == nil, let on, was == nil,
      let own = lived.book.usualSpan(on.night, in: lived.calendar),
      // Usual times that move after someone chose theirs can be 2 hours later still.
      own.lock.timeIntervalSince(on.span.lock) > (makesPlans ? 8 : 6) * 3600
    {
      wrong = "over 6 hours early"
    }
  }

  /// A timer that's there starts by then, and its call is a look, which sets the others. When no timer
  /// would start then with all of them set, as for the end of a pause, nothing is missing.
  private func isWoken(by last: Date) -> Bool {
    let (now, calendar) = (lived.now, lived.calendar)
    let night = Night(containing: now, in: calendar)
    func starts(_ timer: LockTimer) -> Bool {
      switch timer.hours {
      case .once(let span): now < span.lock && span.lock <= last
      case .daily(let from, _):
        (0...8).contains { days in
          let start = night.adding(days, in: calendar).date(at: from, in: calendar)
          return start.map { now < $0 && $0 <= last } ?? false
        }
      }
    }
    return lived.phone.timers.values.contains { starts($0.timer) }
      || !lived.book.wantedTimers(at: now, in: calendar).contains {
        $0.starts(at: last, in: calendar)
      }
  }

  /// The app ends right after half of its answers, and the timers there are have to do.
  private mutating func answered(_ ask: LockCommand?) {
    tally.unfinished += 1
    if wrong == nil, lived.isShut || lived.book.isAnythingOn {
      wrong = "answered before every timer was set, with something locked"
    }
    if wrong == nil, let next = lived.book.nextLock(after: lived.now, in: lived.calendar),
      !isWoken(by: next.starts)
    {
      wrong = "nothing wakes the lock by \(next.starts)"
    }
    guard Int.random(in: 0..<2, using: &ends) == 0 else {
      story.append(.happened("the app ends after its answer"))
      return
    }
    look(nil, .app)
  }

  /// The clock was set ahead when this lock began by itself, by over an hour, and now it's right again.
  private func isPutRight(since on: NightOn) -> Bool {
    let step = LockNumbers.clockStep
    return on.from == nil && on.ahead ?? 0 > step && lived.book.night?.ahead ?? 0 <= step
      && abs(lived.book.clock?.ahead ?? 0) <= LockNumbers.nearlyRight
  }

  /// A lock that's on keeps the end it was given: never later, and never sooner but by getting up,
  /// undoing, ending an early lock or deleting everything.
  private mutating func brokenPromise(
    _ was: Double?, _ ask: LockCommand?, _ answer: LockAnswer?, _ hidden: Hidden?, _ on: NightOn?
  ) -> String? {
    let end = lived.book.night.map { realSeconds + $0.span.unlock.timeIntervalSince(lived.now) }
    promised = end
    guard var was else { return nil }
    switch hidden {
    case .wentBack:
      // How much is left can't be known, so that lock is over.
      return on != nil && lived.book.night == on ? "kept a lock that can't be timed" : nil
    case .set(let by, let mayBeSeen):
      // The clock on the wall is all there is to go by, and by that one the end is where it was.
      if !mayBeSeen || end.map({ abs($0 - was) > 61 }) ?? true { was -= by }
    case nil: break
    }
    if let on, isPutRight(since: on) {
      // It's as if the wrong clock had never begun it: still to come, or on until the end they chose.
      let due = lived.book.due(at: lived.now, in: lived.calendar)
      guard let night = lived.book.night else {
        return due == nil ? nil : "a clock that was put right let them out"
      }
      return night.span == due?.span ? nil : "not the end they chose, by the right clock"
    }
    if let end, abs(end - was) > 61, realSeconds < was { return "the end moved by \(end - was)" }
    if end == nil, realSeconds < was - 61 {
      let isEnding = story.suffix(12).contains {
        if case .look(.endEarlyLock, _, _, _, _, _, _) = $0 { true } else { false }
      }
      if let ask, Self.mayEnd.contains(ask), answer?.refusal == nil { return nil }
      // The clock was set, and iPhone took no timer for the end it now has, so it opened.
      if lived.book.timers.refused.contains(where: { $0.hasPrefix("end.") }) { return nil }
      // iPhone dropped its timers and took no new one that would open them, so they open at once.
      let last = lived.now + (was - realSeconds)
      let opens = lived.phone.timers.values.contains {
        $0.timer.frees(last, in: lived.calendar)
      }
      if !lived.book.timers.refused.isEmpty, !opens { return nil }
      return isEnding ? nil : "ended \(was - realSeconds) seconds early"
    }
    return nil
  }

  private var counted: Night?
  /// What the widget was last given, and hasn't been told to forget by someone's hand.
  var held: WidgetAnswer?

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
      if let same = night.sameOne {
        tally.sameOne += 1
        if same < 1 || same > night.unlocks { wrong = wrong ?? "\(same) of \(night.unlocks)" }
      }
    }
  }

  private mutating func press() {
    let now = lived.now
    let next = lived.status.span ?? Span(lock: now + 3600, unlock: now + 36_000)
    let minutes = Double(Int.random(in: -90...90, using: &dice)) * 60
    let asks: [LockCommand] = [
      .lockNow(from: .app), .lockNow(from: .widget), .undo(from: .app),
      .lockLater(next.lock + minutes),
      .turnIn(next.lock + minutes, with: home.id),
      .tonight(Span(lock: next.lock + minutes, unlock: next.unlock - 1800)),
      .skipTonight, .useUsualTonight, .unlock(.urgent), .unlockForHelp,
      .unlock(.fiveMinutes), .unlock(.fiveMinutes), .keepLocked,
      .lockAgain, .imUp, .resume, .resume,
      .pause(.chosen, until: now + 90_000 + minutes),
      .setUsual(hours(moved: Int(minutes / 300) * 5)), .endEarlyLock,
      .choose(AppChoice(data: Data([2]), count: 4)),
      .saveDaytime(daytime()), .skipDaytimeToday(home.id),
      .deleteDaytime(home.id),
      .choose(AppChoice(data: Data([9]), count: 1), for: home.id),
    ]
    let ask = asks.randomElement(using: &dice)
    let wake = chance(50) ? LockWake.app : .tap
    if ask == .unlock(.fiveMinutes), wake == .app { tapALockedApp() }
    look(ask, wake)
  }

  /// "Unlock my apps" on one of two, and then the app opens.
  private mutating func tapALockedApp() {
    lived.phone.tapped = Tapped(mark: chance(50) ? "one" : "other")
    look(nil, .tap)
    lived.phone.tapped = nil
  }
}
