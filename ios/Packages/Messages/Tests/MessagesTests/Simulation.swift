import Foundation
import Promises
import StandIns
import Synchronization

@testable import Messages

/// One made-up person's 60 days: the app and the widget looking, friends writing, the phone dying,
/// restarting and travelling, and life changing. Everything random comes from the seed.
struct SimulatedLife {
  static let days = 60

  struct Delivered {
    let planned: Planned
    let situation: Situation
    let calendar: Calendar
    let hours: (lock: TimeOfDay, wake: TimeOfDay)
  }

  let seed: Int
  var dice: Dice
  var person: Person
  var lock: TimeOfDay
  var wake: TimeOfDay
  var situation: Situation
  var delivered: [Delivered] = []
  /// The zone each was counted in. Travel afterwards doesn't count it again.
  private var countedIn: [String: Calendar] = [:]
  /// What was answered or put off, and the date it was.
  private var putAway: [String: Date] = [:]
  var faults: [String] = []
  let centre = FakeCentre()
  /// Where the phone thinks it is now, which answers are counted by.
  private let here: Here
  var messenger: Messenger
  var postbox: Postbox
  let friends = StandInFriends.some(5)

  private static let zones = [
    "America/Toronto", "Europe/London", "Asia/Kolkata", "America/Los_Angeles",
    "Australia/Adelaide", "Pacific/Auckland",
  ]

  init(_ seed: Int) {
    self.seed = seed
    var dice = Dice(seed: UInt64(seed))
    var person = People.all[seed % People.all.count]
    // Early birds, night owls and people who sleep by day.
    let locks = [21 * 60, 22 * 60 + 30, 23 * 60 + 10, 0, 90, 3 * 60, 8 * 60 + 30]
    let lock = TimeOfDay(minutes: locks[Int.random(in: 0..<locks.count, using: &dice)])
    let wake = lock.adding(Int.random(in: 390...570, using: &dice))
    if seed % 3 == 0 {
      person.timeZone = Self.zones[Int.random(in: 0..<Self.zones.count, using: &dice)]
    }
    self.dice = dice
    self.person = person
    self.lock = lock
    self.wake = wake
    situation = person.situation
    var history = History()
    history.started = Night(year: 2027, month: 2, day: 19)
    history.askYes = seed % 2 == 0 ? Date(timeIntervalSince1970: 1_803_000_000) : nil
    here = Here(person.calendar)
    messenger = Self.messenger(history, here)
    postbox = Postbox(messenger, centre: centre)
  }

  private static func messenger(_ history: History, _ here: Here) -> Messenger {
    Messenger(appName: name, health: { .clear }, history: history, calendar: { here.calendar })
  }

  mutating func chance(_ percent: Int) -> Bool { Int.random(in: 0..<100, using: &dice) < percent }

  mutating func live() async {
    // 2027-02-20, so both the American and the European clock changes fall inside.
    var moment = Date(timeIntervalSince1970: 1_803_110_400)
    let end = moment.addingTimeInterval(Double(Self.days) * 86_400)
    var deadUntil = Date.distantPast
    var seen = moment
    while moment < end {
      moment += Double(Int.random(in: 1800...(32 * 3600), using: &dice))
      // The battery: nothing runs and nothing arrives.
      if chance(2) {
        deadUntil = moment + Double(Int.random(in: 3600...(3 * 86_400), using: &dice))
      }
      let due = await centre.deliver(until: moment)
      for each in due where each.at >= deadUntil || each.at < seen { deliver(each) }
      seen = moment
      if moment < deadUntil { continue }
      if chance(2) { restart() }
      if chance(2) {
        person.timeZone = Self.zones[Int.random(in: 0..<6, using: &dice)]
        here.calendar = person.calendar
      }
      if chance(1) { changeLife() }
      await run(at: moment)
    }
  }

  private mutating func deliver(_ planned: Planned) {
    delivered.append(
      .init(
        planned: planned, situation: situation,
        calendar: countedIn[planned.identifier] ?? person.calendar, hours: (lock, wake)))
  }

  private mutating func restart() {
    guard let data = try? JSONEncoder().encode(messenger.history),
      let history = try? JSONDecoder().decode(History.self, from: data)
    else { return faults.append("history didn't come back") }
    if history != messenger.history { faults.append("history changed on the way through") }
    messenger = Self.messenger(history, here)
    postbox = Postbox(messenger, centre: centre)
  }

  private mutating func changeLife() {
    let answers: [Situation] = [
      [], .troubleSleeping, [.troubleSleeping, .justTheLock], .justTheLock, .healthCaution,
      .newBaby, .hardTime, .ill, .away, .somethingBig,
    ]
    situation = answers[Int.random(in: 0..<answers.count, using: &dice)]
  }

  private mutating func snapshot(at now: Date) -> Snapshot {
    let states: [LockState] = [
      .broken(.accessOff), .skipped, .away, .paused(.ill, until: now + 2 * 86_400), .due,
      .overdue(since: now - 600),
    ]
    let state = chance(8) ? states[Int.random(in: 0..<states.count, using: &dice)] : nil
    let offers: [PlanChange] = [
      .earlier(lock: lock.adding(-15)), .lockLater(lock.adding(20)), .lockSooner(lock.adding(-20)),
      .goBack(lock: lock.adding(30)),
      .weekends(lock: lock.adding(60), unlock: wake.adding(60)),
    ]
    let offer = chance(10) ? offers[Int.random(in: 0..<offers.count, using: &dice)] : nil
    let slept = Int.random(in: 200...560, using: &dice)
    var snapshot = phone(
      person, at: now, state: state, lock: lock, wake: wake, slept: slept, offer: offer,
      situation: situation)
    if chance(10) {
      var night = snapshot.nights.removeLast()
      let start = now - Double(Int.random(in: 8...30, using: &dice) * 3600)
      night = NightRecord(
        night: night.night, planned: Span(lock: start, unlock: start + 8 * 3600),
        start: .late(minutes: 14), end: .onTime, version: 1)
      snapshot.nights.append(night)
    }
    return snapshot
  }

  private mutating func run(at now: Date) async {
    let snapshot = snapshot(at: now)
    await postbox.replan(snapshot, appIsOpen: chance(40))
    for each in await centre.waitingNow() where each.at >= now {
      let topics = each.message.message.topics
      if let fault = Rules.hidden(topics, from: situation) {
        faults.append("\(fault) still waiting: \(each.message.message.id)")
      }
    }
    if chance(12) { await friendWrites(snapshot) }
    await look(snapshot)
  }

  private mutating func friendWrites(_ snapshot: Snapshot) async {
    // Several at once, which is when the limit matters.
    for _ in 0..<Int.random(in: 1...5, using: &dice) {
      let friend = friends[Int.random(in: 0..<friends.count, using: &dice)]
      let events: [FriendEvent] = [
        .goToBed(friend, mayLock: true), .turnIn(friend, at: lock, mayAccept: true),
        .gave(friend, window: "Orbit"),
      ]
      let event = events[Int.random(in: 0..<events.count, using: &dice)]
      if let planned = messenger.notification(for: event, snapshot) {
        _ = await postbox.send(planned)
        for each in await centre.waitingNow() where countedIn[each.identifier] == nil {
          countedIn[each.identifier] = person.calendar
        }
      }
    }
  }

  /// What the widget and the home screen say right now.
  private mutating func look(_ snapshot: Snapshot) async {
    let line = messenger.message(for: snapshot)
    let question = messenger.question(for: snapshot)
    let card = messenger.card(for: snapshot)
    if question != nil, card != nil { faults.append("a card and a question at once") }
    for shown in [line, question, card].compactMap({ $0 }) {
      let message = shown.message
      if let at = putAway[message.id],
        Context.date(of: at, person.calendar) == Context.date(of: snapshot.now, person.calendar)
      {
        faults.append("back the same day: \(message.id)")
      }
      if let fault = Rules.hidden(message.topics, from: situation) {
        faults.append("\(fault) shown: \(message.id)")
      }
      if snapshot.lock.isNight, !message.topics.isDisjoint(with: Rules.notAtNight) {
        faults.append("asked or offered at night: \(message.id)")
      }
    }
    for waiting in [question, card].compactMap({ $0?.message }) {
      messenger.shown(waiting.id, at: snapshot.now)
      if chance(50) {
        let answers: [MessageAnswer] = [.yes, .notNow, .no, .ignored]
        let answer = answers[Int.random(in: 0..<answers.count, using: &dice)]
        // Said on the home screen or a message, or by a button that sends something else.
        if answer != .ignored, chance(50), let button = waiting.buttons.first {
          await messenger.heard(button.command, at: snapshot.now)
          if case .answer = button.command {
            putAway[waiting.id] = snapshot.now
          }
          continue
        }
        await messenger.answered(waiting.id, answer, at: snapshot.now)
        if answer != .ignored {
          putAway[waiting.id] = snapshot.now
        }
      }
    }
  }
}

private final class Here: Sendable {
  private let held: Mutex<Calendar>
  init(_ calendar: Calendar) { held = Mutex(calendar) }
  var calendar: Calendar {
    get { held.withLock { $0 } }
    set { held.withLock { $0 = newValue } }
  }
}

/// The promises, written here again so the code under test doesn't grade itself.
enum Rules {
  static let notAtNight: Set<Message.Topic> = [
    .question, .suggestion, .windows, .test, .planChange,
  ]

  static func hidden(_ topics: Set<Message.Topic>, from situation: Situation) -> String? {
    // The driving warning is for everyone.
    if situation.contains(.justTheLock),
      !topics.isSubset(of: [.lockTime, .lockFault, .reminder, .driving]),
      !(topics.contains(.theyAsked) && topics.isSubset(of: [.friends, .windows, .theyAsked]))
    {
      return "more than the lock"
    }
    if situation.contains(.troubleSleeping),
      !topics.isDisjoint(with: [.sleepTimes, .sleepLength, .nap, .comparison, .earlierLock])
    {
      return "a sleep time"
    }
    if situation.contains(.newBaby),
      !topics.isDisjoint(with: [.sleepTimes, .sleepLength, .suggestion, .question, .reminder])
    {
      return "something a new parent turned off"
    }
    if situation.contains(.hardTime),
      !topics.isDisjoint(with: [.suggestion, .question, .reminder])
    {
      return "something for a hard time"
    }
    return nil
  }
}
