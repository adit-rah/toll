import Foundation
import Promises
import StandIns
import TheDay
import Trials

@testable import CantSleepPages
@testable import LockSettingsPages
@testable import SettingsPages
@testable import SetupPages

/// One thing that can be on: how a moment looks while it is, and what turns it off.
struct Way: Sendable {
  let name: String
  let on: @Sendable (inout Snapshot) -> Void
  let off: @Sendable (AppCommand) -> Bool
  /// Why nothing in the app turns it off yet. Nil for everything that can be turned off.
  let stuck: String?

  init(
    _ name: String, stuck: String? = nil, off: @escaping @Sendable (AppCommand) -> Bool,
    on: @escaping @Sendable (inout Snapshot) -> Void
  ) {
    (self.name, self.stuck, self.off, self.on) = (name, stuck, off, on)
  }

  init(
    _ name: String, off: AppCommand?, on: @escaping @Sendable (inout Snapshot) -> Void
  ) {
    self.init(name, off: { $0 == off }, on: on)
  }

  /// Whether taps from the tabs, at a morning or an evening while it's on, send what turns it off.
  var canBeTurnedOff: Bool {
    [TimeOfDay(18, 20), TimeOfDay(7, 5)].contains { time in
      var now = Snapshot.standIn(Days.person, at: time)
      on(&now)
      let entrances = House.tabs.union(Setup.unfinished(now))
      return House.walk(from: entrances, at: [(now, 8)], until: off).sent.contains(where: off)
    }
  }
}

/// Every situation and every setting a page can turn on. A new one gets a row.
enum Ways {
  static let all: [Way] = situations + lock + switches + friends + other

  /// The one that ends by itself, the same evening.
  static let endsByItself: Situation = .veryShortNight

  static let situations: [Way] =
    [
      ("a new baby", Situation.newBaby), ("a hard time", .hardTime), ("shifts", .shifts),
      ("Ramadan", .ramadan), ("something big", .somethingBig), ("ill", .ill), ("away", .away),
    ].map { name, situation in
      Way(name, off: .plan(.set(situation, false))) { $0.situation.insert(situation) }
    }

  /// What each situation row turns off, and the ones below.
  static let listed: Situation = [
    .newBaby, .hardTime, .shifts, .ramadan, .somethingBig, .ill, .away, .troubleSleeping,
    .healthCaution, .justTheLock,
  ]

  private static func inState(_ state: LockState, _ old: LockStatus) -> LockStatus {
    LockStatus(
      state, span: old.span, apps: old.apps, unlocksLeft: old.unlocksLeft, version: old.version)
  }

  private static func early(_ now: inout Snapshot, undo: Bool) {
    let locked = Locked(
      since: now.now - 60, early: true, undoUntil: undo ? now.now + 300 : nil,
      locksAgain: now.now + 3600)
    now.lock = inState(.locked(locked), now.lock)
    let status = now.lock
    now.would = { _ in .done(status) }
  }

  private static let lock: [Way] = [
    Way("locked early, just now", off: .lock(.undo(from: .app))) { early(&$0, undo: true) },
    Way("locked early", off: .lock(.endEarlyLock)) { early(&$0, undo: false) },
    Way("paused", off: .lock(.resume)) { $0.lock = inState(.paused(.chosen, until: nil), $0.lock) },
    Way("tonight skipped", off: .lock(.useUsualTonight)) { now in
      // The stand-in lock skips, so that it can say what taking that back would do.
      let time = now.calendar.dateComponents([.hour, .minute], from: now.now)
      let at = TimeOfDay(time.hour ?? 0, time.minute ?? 0)
      now = .standIn(Days.person, at: at, state: .skipped)
      let lock = now.lock
      let next = lock.span.map { Span(lock: $0.lock + 86_400, unlock: $0.unlock + 86_400) }
      now.lock = LockStatus(
        .skipped, span: next, apps: lock.apps, unlocksLeft: lock.unlocksLeft,
        version: lock.version, tonight: .skipped)
    },
    Way("free time", off: .evening(.endFreeTime)) {
      $0.freeTime = DateInterval(start: $0.now - 600, duration: 3600)
    },
    Way("asking about free time", off: .evening(.askAboutFreeTime(false))) {
      $0.asksAboutFreeTime = true
    },
    Way("not asking about free time", off: .evening(.askAboutFreeTime(true))) {
      $0.asksAboutFreeTime = false
    },
    Way("vibration when apps lock", off: feel(.vibrate(false))) {
      $0.own[LockFeel.keptKey] = .init(vibrate: true)
    },
    Way("a note when apps lock", off: feel(.note(false))) {
      $0.own[LockFeel.keptKey] = .init(note: true)
    },
  ]

  private static func feel(_ change: LockFeel.Change) -> AppCommand? {
    (try? OwnCommand(LockFeel.part, change)).map(AppCommand.own)
  }

  /// Each kind of notification, both ways.
  private static let switches: [Way] = MessageSwitch.allCases.flatMap { which in
    [true, false].map { isOn in
      Way(
        "\(which.rawValue) \(isOn ? "on" : "off")",
        off: .turn(message: which.rawValue, on: !isOn)
      ) {
        $0.own[.switchedOff] = isOn ? [] : [which.rawValue]
        let reminder = PlanLine(.reminder, at: TimeOfDay(21, 0), reason: .theyChose)
        $0.plan = Plan(lines: [reminder], from: .typed)
      }
    }
  }

  private static let sam = UUID(uuidString: "5A000000-0000-0000-0000-000000000001") ?? UUID()

  private static func friend(
    _ name: String, off: FriendCommand, _ change: @escaping @Sendable (inout FriendsNow) -> Void,
    pinned: Bool = false, quiet: Bool = false
  ) -> Way {
    Way(name, off: .friends(off)) { now in
      let friend = Friend(
        id: sam, name: "Sam", look: WindowLook(window: .rooftops, shape: .plain, frame: .night),
        timeZone: nil, pinned: pinned, isQuiet: quiet, since: now.night)
      now.friends = [friend]
      now.friendsNow = FriendsNow(place: .here, friends: [friend])
      now.friendsNow.windows = [
        sam: FriendWindow(look: friend.look, hour: .evening, lightIsOn: true)
      ]
      change(&now.friendsNow)
    }
  }

  private static let friends: [Way] = [
    friend("Friends", off: .turnOff) { _ in },
    friend("a friend who can say go to bed", off: .mayTellMeToGoToBed(false)) {
      $0.settings.mayTellMe = true
    },
    friend("nobody can say go to bed", off: .mayTellMeToGoToBed(true)) {
      $0.settings.mayTellMe = false
    },
    friend("day or night shown", off: .shareTimeZone(false)) { $0.settings.sharesTimeZone = true },
    friend("day or night hidden", off: .shareTimeZone(true)) { $0.settings.sharesTimeZone = false },
    friend("a pinned friend", off: .pin(sam, false), { _ in }, pinned: true),
    friend("a quiet friend", off: .hearAgain(sam), { _ in }, quiet: true),
  ]

  private static let other: [Way] = [
    Way(
      "trouble sleeping", off: .plan(.set(.troubleSleeping, false)),
      on: {
        $0.situation.insert(.troubleSleeping)
        var kept = SetupKept()
        kept.finished = true
        $0.own[.setup] = kept
      }),
    Way("just the lock", off: .plan(.told(question: "justTheLock", answers: ["no"]))) {
      $0.situation.insert(.justTheLock)
      var kept = SetupKept()
      kept.finished = true
      $0.own[.setup] = kept
    },
    Way("a careful health answer", off: .plan(.forget(fact: "health.answer"))) {
      $0.situation.insert(.healthCaution)
      $0.facts[.healthAnswer] = Fact(.careful, source: .told, asOf: $0.now)
    },
    Way("a ten-day test", off: trial(.end)) { now in
      var trials = Trials()
      var dice = SystemRandomNumberGenerator()
      now.facts[.lastReview] = Fact(
        now.night.adding(-7, in: now.calendar), source: .told, asOf: now.now)
      now.facts[.recentSleepStarts] = Fact(
        (-14..<0).map { SleepStart(now.night.adding($0, in: now.calendar), .init(23, 40)) },
        source: .measured(nights: 14), asOf: now.now)
      now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
      trials.carryOut(.start(Days.pair(now)), Days.around(now), using: &dice)
      now.own.trials = trials
    },
    Way(
      "a gap's timer",
      stuck:
        "only the gap's own page starts it and ends it, and it ends by itself after 10 minutes",
      off: { $0 == day(.endTimer) },
      on: {
        var kept = DayKept()
        kept.carryOut(.startTimer, at: $0.now, in: $0.calendar)
        $0.own.day = DayNow(kept: kept)
        $0.allowed[.calendar] = true
      }),
    Way("a voice that's playing", off: voice(.stop)) {
      $0.own[.listening] = Listening(.seaside, at: $0.now, in: $0.calendar)
    },
  ]

  private static func trial(_ command: TrialCommand) -> AppCommand? {
    (try? OwnCommand(TrialCommand.part, command)).map(AppCommand.own)
  }
  private static func day(_ command: DayCommand) -> AppCommand? {
    (try? OwnCommand(DayCommand.part, command)).map(AppCommand.own)
  }
  private static func voice(_ command: VoiceCommand) -> AppCommand? {
    (try? OwnCommand(VoiceCommand.part, command)).map(AppCommand.own)
  }
}
