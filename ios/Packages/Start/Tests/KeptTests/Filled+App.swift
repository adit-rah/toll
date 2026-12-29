import Foundation
import Guess
import Keeping
import Promises
import Start
import Trouble

@testable import Messages
@testable import PlanEngine
@testable import SavedFiles

/// Made-up values with something in every field.
enum Made {
  static let date = Date(timeIntervalSinceReferenceDate: 800_000_000.25)
  static let later = date.addingTimeInterval(3600)
  static let night = Night(year: 2026, month: 10, day: 9)
  static let next = Night(year: 2026, month: 10, day: 10)
  static let time = TimeOfDay(21, 45)
  static let morning = TimeOfDay(6, 30)
  static let span = Span(lock: date, unlock: later)
  static let bytes = Data([1, 2, 3])
  static let look = WindowLook(window: .openSea, shape: .arch, frame: .wood)

  static func id(_ n: UInt8) -> UUID {
    UUID(uuid: (n, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15))
  }

  static let usual = UsualHours(
    weeknights: .init(lock: time, unlock: morning, byHand: true),
    weekend: .init(lock: TimeOfDay(23, 5), unlock: TimeOfDay(8), byHand: true))
  static let rules = NightRules(unlocksAWeek: 5, onlyAtHome: true)
  static let apps = AppChoice(data: bytes, count: 4, keptOpen: Data([9]))
  static let daytime = DaytimeLock(
    id: id(1), name: "Work", weekdays: [2], from: TimeOfDay(9), to: TimeOfDay(17), place: id(2),
    on: true)
  static let record = NightRecord(
    night: night, planned: span, start: .late(minutes: 12), end: .late(minutes: 3), unlocks: 2,
    urgent: 1, version: 7, from: .widget, unlockedAt: [later], firstUse: date, whyNotDue: .away,
    sameOne: 2)

  static var state: State {
    var state = State()
    state.answers = Answers(
      keepsUp: [.cantStopThinking], troubleOften: true, health: true, sleepyByDay: true,
      justTheLock: true, under18: true, coffee: .morning, alarm: true, outside: true, bedTime: time,
      lieAwake: true, sleepsInDay: true, easyStart: true, wantsMore: true, enough: true)
    (state.answers.awakeStops, state.answers.monthlyReviews) = (true, true)
    state.answers.saidAfternoons = true
    state.long = LongLook(
      nights: [.init(night: night, minutes: 400)],
      found: TwelveWeeks(.longer, before: 400, after: 425), began: night, closed: true)
    let times = Usual.Times(asleep: time, awake: morning)
    state.typed = .init(week: times, weekend: times)
    state.lockTimes = usual
    state.earlyWake = .init(night: night, time: morning, agreed: date)
    state.days = [SleepDay(asleep: date, wake: later, zone: "Europe/Paris", from: .steps)]
    state.situations = [.init(raw: 4, from: night, to: next)]
    state.own = ["dimLights": Own(time: time, ends: morning)]
    state.removed = [.lastCoffee]
    state.added = [.alarm]
    state.history = [
      PlanEvent(
        at: date, what: .changed(.earlier(lock: time)), before: time, after: morning,
        why: .answered(.sooner))
    ]
    state.started = night
    state.zone = "Europe/Paris"
    state.zoneChanged = night
    state.moves = .init(
      earlier: 15, steps: 1, baseAsleep: time, baseLock: time, reference: time, backTo: time,
      holdUntil: next, sooner: .init(steps: 1, answer: "yes"), wentBack: true,
      verdict: .init(review: night, failed: true, holding: true), saidAsFar: true)
    state.waits = .init(
      quietUntil: night, kept: ["weekends": night], lockByHand: night, wakeByHand: night,
      handLock: time, lastChange: night, answered: night, askedWeekend: true, steadyMornings: true,
      declined: ["earlyStart": night], lateNo: .init(night: night, lock: date, times: 2),
      helping: night, unlockedAsked: night)
    state.waits.awake = [.init(review: night, yes: true)]
    state.waits.reviewed = night
    state.event = .init(night: night, lastEnd: date, firstStart: later)
    state.tonight = .init(night: night, change: .lateEvent(lock: date))
    state.clocks = .init(night: night, minutes: 60)
    state.unsure = [.awake]
    state.testRunning = true
    state.testHides = ["dimLights": [night]]
    state.testTimes = ["lastCoffee": [.init(night: night, at: .init(14, 50))]]
    state.sentEarlier = night
    state.since = night
    state.forgotLast = night
    state.forgotAt = date
    state.big = ComingUp(first: night, last: next)
    state.busy = .init(until: next, off: true, days: 4)
    state.ramadan = .init(
      times: Ramadan(
        first: night, suhoor: morning, backToSleep: morning, up: morning, lock: time,
        secondLockName: "Back to sleep"),
      before: usual, onTheLock: true)
    state.working = .init(
      shifts: Shifts(
        byWeekday: [2: .night], times: [.night: .init(asleep: time, awake: morning)],
        askEachDay: true),
      before: usual)
    return state
  }

  static var history: History {
    var history = History()
    history.started = night
    history.kinds = [
      "reminder": .init(
        lastShown: date, shown: 1, done: 2, ignored: 3, noes: 4, noUntil: later, answeredAt: date,
        fewer: 5)
    ]
    history.sent = [
      .init(id: "reminder", at: date, slot: .night, asks: true, answered: true, settled: true)
    ]
    history.today = .init(day: night, id: "card", settled: true)
    history.answeredQuestions = ["coffee"]
    history.held = ["card": date]
    history.asked = ["ask-coffee": .init(days: [night], no: night)]
    history.questionDays = [night]
    history.skipsInARow = 2
    history.questionsQuietUntil = date
    history.quietUntil = date
    history.off = [.cards]
    history.askYes = date
    history.usualOpen = time
    history.friendSound = false
    history.faultTold = true
    history.unsettled = ["day"]
    let friend = Friend(
      id: id(3), name: "Quill", look: look, timeZone: "Asia/Kolkata", goesOutAt: time,
      saidGoodnight: night, pinned: true, isQuiet: true, mayTellMe: true, since: night)
    history.gifts = [.init(friend: friend, window: "lake", at: date)]
    return history
  }

  static var allNights: AllNights {
    var all = AllNights()
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    // Its lock ends later, so it's still going on.
    let now = span.lock.addingTimeInterval(60)
    let tonight = NightRecord(
      night: Night(containing: now, in: calendar), planned: span, start: .late(minutes: 12),
      end: .late(minutes: 3), unlocks: 2, urgent: 1, version: 7, from: .widget,
      unlockedAt: [later], firstUse: date, whyNotDue: .away, sameOne: 2)
    all.add([tonight], at: now, in: calendar)
    all.hasEarlier = true
    return all
  }

  static let settings = SettingsCopy(
    usual: usual, rules: rules, daytime: [daytime], phone: "a phone", justTheLock: true)
  static let homeOrder = HomeOrder(
    order: HomeOrder.Part.allCases.reversed(), hidden: [.thisWeek])
  static let eraseNote = EraseNote(
    asked: date, left: [.box], names: ["box": ["one"]], telling: .waiting, told: [.waiting])
  static let told: Told = {
    var told = Told()
    told.heard([Fault(.lost, file: "plan.json", since: date, last: date)], at: date)
    return told
  }()
  static var guesses: GuessBook {
    let likely = Likely(low: 640, middle: 690, high: 760)
    let guess = Guess(asleep: likely, wake: likely, from: .steps)
    return GuessBook([
      Scored(
        night: night, guess: guess, rival: Clock(asleep: 700, wake: 1140),
        actual: Clock(asleep: 710, wake: 1150))
    ])
  }

  static var phoneSaid: PhoneSaid {
    var said = PhoneSaid()
    (said.allowed, said.healthHasMore) = (["notifications": true, "screenTime": true], true)
    return said
  }
  static let waiting = WaitingSave(
    was: Data("before".utf8), now: Data("after".utf8), isUnseen: true)
  static let upkeep = Upkeep.Note(
    first: date, build: "7", ran: date, trying: "leftovers", gaveUp: ["todaysShape"])
}
