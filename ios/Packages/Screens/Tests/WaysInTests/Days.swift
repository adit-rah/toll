import Alarm
import Foundation
import Promises
import Proof
import ShopRules
import StandIns
import TheDay
import Trials

@testable import FriendsPages
@testable import SetupPages
@testable import TrialPages

/// The moments the app is walked at: one made-up person through a day and in every state of the lock,
/// then the same hours with each situation on and with each kind of thing there is to keep.
enum Days {
  static let person = People.losesTrack
  /// In the morning, by day, in the evening and at night.
  private static let hours = [TimeOfDay(7, 5), .init(18, 20), .init(1, 14)]
  /// For what only the evening offers, so that the walk stays quick.
  private static let evening = [TimeOfDay(18, 20)]

  /// One person through a day, where every state of a page is worth tapping.
  static let plain: [Snapshot] = Moments.of(person)

  static let varied: [Snapshot] = situations + friends + kept + asked + history + shop + others

  /// What the shop can have to show: prices, a free one earned, and a gift with nowhere to go.
  private static var shop: [Snapshot] {
    let prices = ["window.lake": "$1", "window.every": "$6"]
    let shelves = [
      Shelf(prices: prices, freeToChoose: 1), Shelf(stranded: WindowID(rawValue: "lake")),
    ]
    return shelves.flatMap { shelf in each(evening) { $0.own[.shop] = shelf } }
  }

  /// Some weeks of nights and of a plan, and something to do tomorrow.
  private static var history: [Snapshot] {
    [TimeOfDay(7, 5), .init(18, 20)].map { time in
      // A Sunday, early in a month, with the month before it written down.
      let night = Night(year: 2027, month: 1, day: 3)
      var now = Snapshot.standIn(person, at: time, night: night)
      now.past = (-84..<0).map { back in
        let one = now.night.adding(back, in: now.calendar)
        let span = one.span(lock: .init(23), unlock: .init(7), in: now.calendar)
        return PastNight(
          one, NightRecord(night: one, planned: span, start: .onTime, end: .onTime, version: 1))
      }
      now.planHistory = [
        PlanEvent(at: now.now - 86_400 * 60, what: .started(lock: .init(23))),
        PlanEvent(at: now.now - 86_400 * 30, what: .added(.dimLights)),
      ]
      now.facts[.lastReview] = Fact(
        now.night.adding(-7, in: now.calendar), source: .told, asOf: now.now)
      now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
      now.facts[.recentSleepStarts] = Fact(
        (-14..<0).map { SleepStart(now.night.adding($0, in: now.calendar), .init(23, 40)) },
        source: .measured(nights: 14), asOf: now.now)
      now.own.trials = Trials()
      now.facts[.planAsks] = Fact(
        [.awakeLonger, .keptEightWeeks, .unlockedOften], source: .told, asOf: now.now)
      now.facts[.freeMinutes] = Fact(
        (-14..<0).map { FreeMinutes(night: now.night.adding($0, in: now.calendar), minutes: 60) },
        source: .told, asOf: now.now)
      now.tasks = [TomorrowsTask(id: UUID(), text: "Milk", night: now.night)]
      return now
    }
  }

  /// No unlocks left, a lock made early, someone who sleeps by day, and an app that broke.
  private static var others: [Snapshot] {
    var found = each {
      let lock = $0.lock
      $0.lock = LockStatus(
        .locked(Locked(since: $0.now - 600)), span: lock.span, apps: lock.apps, unlocksLeft: 0,
        version: lock.version)
    }
    found += each {
      let lock = $0.lock
      let early = Locked(since: $0.now - 60, early: true, locksAgain: $0.now + 3600)
      $0.lock = LockStatus(
        .locked(early), span: lock.span, apps: lock.apps, unlocksLeft: lock.unlocksLeft,
        version: lock.version)
    }
    found += [TimeOfDay(8, 0), .init(14, 0)].map { .standIn(People.shiftWorker, at: $0) }
    // A nap is offered from the morning on. And a lock five minutes from the day's hours.
    found += each([.init(9, 30), .init(11, 0)]) { $0.situation.insert(.veryShortNight) }
    found += each { $0.usual = UsualHours(every: .init(lock: .init(5, 55), unlock: .init(14))) }
    found += each {
      $0.snag = Snag(
        app: "1", iOS: "26.5", phone: "iPhone18,1",
        events: [.init(.notSaved, times: 1, last: $0.now)])
      $0.snagToTell = .notSaved
    }
    // Up early tomorrow, which is what a "No thanks" to the calendar goes on from.
    found += each(evening) {
      $0.own[.alarm] = AlarmChoices(once: .init($0.night, TimeOfDay(4, 0)))
    }
    // A Monday whose week is full of long days.
    var busy = Snapshot.standIn(person, at: .init(13), night: Night(year: 2026, month: 12, day: 21))
    busy.facts[.fullWeek] = Fact(busy.night, source: .told, asOf: busy.now)
    busy.facts[.fullWeekDays] = Fact(4, source: .told, asOf: busy.now)
    found.append(busy)
    // One set of daytime hours more than there's room for.
    found += each(evening) {
      $0.daytime = (1...4).map {
        DaytimeLock(
          id: UUID(), name: "Lock \($0)", weekdays: [2], from: .init(8 + $0), to: .init(12 + $0))
      }
    }
    return found
  }

  private static func each(
    _ times: [TimeOfDay] = hours, _ change: (inout Snapshot) -> Void
  ) -> [Snapshot] {
    times.map { time in
      var now = Snapshot.standIn(person, at: time)
      change(&now)
      return now
    }
  }

  static let walked: [(now: Snapshot, states: Int)] =
    plain.map { ($0, 8) } + varied.map { ($0, 4) }

  static func around(_ now: Snapshot) -> Around { Around(now) }
  static func pair(_ now: Snapshot) -> Pair { Now(now).picking.pair(with: nil) }

  /// Each alone, and with the health question answered each way.
  private static var situations: [Snapshot] {
    (0..<11).flatMap { bit in each(evening) { $0.situation.insert(Situation(rawValue: 1 << bit)) } }
      + [.clear, .careful, .notAsked].flatMap { (health: HealthAnswer) in
        each(evening) { $0.facts[.healthAnswer] = Fact(health, source: .told, asOf: $0.now) }
      }
  }

  private static let sam = Friend(
    id: UUID(uuidString: "5A000000-0000-0000-0000-000000000001") ?? UUID(), name: "Sam",
    look: WindowLook(window: .rooftops, shape: .plain, frame: .night), timeZone: nil,
    since: Night(year: 2026, month: 11, day: 1))

  /// Every place the list can be in, and everything a friend can have sent.
  private static var friends: [Snapshot] {
    let places: [FriendsNow.Place] = [.off, .unread, .looking, .elsewhere, .here]
    let present = FriendsNow.Present(id: "p", friend: sam.id, window: .rooftops)
    let gift = FriendsNow.Present(id: "g", friend: sam.id, window: .rooftops, receipt: Data([1]))
    let invited = FriendsNow.Invited(
      id: "i", name: "Leo", link: URL(string: "https://example.com"), hasEnded: false)
    let stages: [FriendsNow.TurnIn.Stage] = [.asked, .theyAsk, .agreed, .notTonight]
    var found = places.flatMap { place in each(evening) { $0.friendsNow.place = place } }
    var variants: [(inout Snapshot) -> Void] = [
      { $0.friendsNow.goToBed = [sam.id] },
      { $0.friendsNow.lent = present },
      { $0.own[.sharesWindows] = true },
      // Apps lock at the time they agreed.
      { now in
        guard let lock = now.lock.span?.lock else { return }
        now.lock = LockStatus(
          .locked(.init(since: lock)), span: now.lock.span, apps: 6, unlocksLeft: 3, version: 1)
        now.friendsNow.turnIns = [.init(friend: sam.id, at: lock, stage: .agreed)]
      },
      { $0.friendsNow.gifts = [gift] },
      { $0.friendsNow.toCheck = [sam] },
      { $0.friendsNow.invited = [invited] },
      { $0.friendsNow.justHung = [sam.id] },
      { $0.friendsNow.mayChooseWindow = true },
      { $0.friendsNow.settings.goodnight = .byItself },
      { $0.friendsNow.wantsBack = [invited] },
      { $0.friendsNow.isFull = true },
      { $0.friendsNow.joining = .ownLink },
      { $0.friendsNow.joining = .full },
    ]
    variants += stages.map { stage in
      { now in
        now.friendsNow.turnIns = [.init(friend: sam.id, at: now.now + 3600, stage: stage)]
      }
    }
    found += variants.flatMap { variant in
      each(evening) {
        $0.friends = [sam]
        $0.friendsNow = FriendsNow(place: .here, friends: [sam])
        $0.friendsNow.windows = [
          sam.id: FriendWindow(look: sam.look, hour: .evening, lightIsOn: true)
        ]
        $0.facts[.ownWindows] = Fact(
          [OwnWindow(.rooftops, from: .bought)], source: .told, asOf: $0.now)
        $0.facts[.giftPrices] = Fact(
          [WindowPrice(.rooftops, price: "$1")], source: .told, asOf: $0.now)
        variant(&$0)
      }
    }
    return found
  }

  /// Things saved: setup left part way, a day with work in it, and tests at each stage.
  private static var kept: [Snapshot] {
    let gap = [TimeOfDay(14, 0)]
    var day = DayKept()
    day.carryOut(.pick(.calendar("w")), at: Date(timeIntervalSince1970: 0), in: .current)
    var timed = day
    let timer = each(gap) { _ in }.map { now in
      timed.carryOut(.startTimer, at: now.now, in: now.calendar)
      return timed
    }
    let works = [NamedCalendar(id: "w", name: "Work")]
    var found = zip(each(gap) { _ in }, timer).flatMap { now, timed in
      [day, timed, DayKept()].map { kept in
        var now = now
        let busy = [9, 12, 16].map { hour in
          DateInterval(
            start: now.calendar.startOfDay(for: now.now) + Double(hour) * 3600, duration: 7200)
        }
        now.allowed[.calendar] = true
        now.own.day = DayNow(kept: kept, calendars: works, busy: busy)
        return now
      }
    }
    found += each {
      $0.own.trials = Trials()
      $0.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: $0.now)
    }
    found += tests
    found += each { $0.own[.setup] = SetupKept() }
    // The first evening, and the one after it.
    for ago in [0, -1] {
      found += each(evening) {
        var kept = SetupKept()
        kept.finished = true
        kept.firstEvening = $0.night.adding(ago, in: $0.calendar)
        $0.own[.setup] = kept
      }
    }
    return found
  }

  /// A test started, running, ready to look at, and ended.
  private static var tests: [Snapshot] {
    var dice = LifeDice(state: 5)
    let start = Night(year: 2026, month: 12, day: 1)
    var now = Snapshot.standIn(person, at: TimeOfDay(18, 0), night: start)
    now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
    now.own.trials = Trials()
    var found: [Snapshot] = []
    func know(_ now: inout Snapshot, to day: Int) {
      let sleeps = (day - 14..<day).map {
        SleepStart(start.adding($0, in: now.calendar), TimeOfDay(23, 20 + abs($0) % 3 * 10))
      }
      now.facts[.recentSleepStarts] = Fact(sleeps, source: .measured(nights: 14), asOf: now.now)
    }
    know(&now, to: 0)
    var trials = Trials()
    trials.carryOut(.start(Now(now).picking.pair(with: nil)), Around(now), using: &dice)
    now.own.trials = trials
    found.append(now)
    for day in [1, 5, 12, 30] {
      let fresh = Snapshot.standIn(
        person, at: TimeOfDay(10, 0), night: start.adding(day - 1, in: now.calendar))
      (now.now, now.lock, now.tonight) = (fresh.now, fresh.lock, fresh.tonight)
      know(&now, to: day)
      trials.look(at: Around(now))
      now.own.trials = trials
      found.append(now)
    }
    trials.carryOut(.end, Around(now), using: &dice)
    now.own.trials = trials
    return found + [now]
  }

  /// What the plan, the lock and the app itself can have to say.
  private static var asked: [Snapshot] {
    let questions: [PlanQuestion] = [
      .sooner, .awakeLonger, .keptEightWeeks, .asFarAsItGoes, .keepsUp, .health,
    ]
    var found = each(evening) {
      $0.facts[.planAsks] = Fact(questions, source: .told, asOf: $0.now)
      $0.facts[.asksAfternoons] = Fact(true, source: .told, asOf: $0.now)
      $0.facts[.twelveWeeks] = Fact(
        TwelveWeeks(.longer, before: 400, after: 430), source: .told, asOf: $0.now)
      $0.facts[.lastReview] = Fact(
        $0.night.adding(-7, in: $0.calendar), source: .told, asOf: $0.now)
    }
    let changes: [PlanChange] = [
      .earlier(lock: .init(23)), .lockLater(.init(23, 30)), .lateEvent(lock: .distantFuture),
    ]
    found += changes.flatMap { change in
      each(evening) { $0.offer = PlanOffer(id: UUID(), change: change, ends: $0.now + 86_400) }
    }
    found += each(evening) { now in
      let lines = PlanLineKind.allCases.map {
        PlanLine($0, at: TimeOfDay(22, 0), ends: TimeOfDay(22, 30), reason: .theyChose)
      }
      now.plan = Plan(lines: lines, from: .typed)
    }
    return found
  }
}

private struct LifeDice: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state = state &* 6_364_136_223_846_793_005 &+ 1
    return state
  }
}
