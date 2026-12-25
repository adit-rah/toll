import Foundation
import Promises
import StandIns

/// A made-up group of friends, each with a phone. Phone 0 is the one we look at.
public protocol Circle: Sendable {
  /// Pairs everyone with everyone, as invitations would.
  func meet(at now: Date) async
  func friends(_ member: Int) -> any FriendsPart
  /// The phone did something, or its owner pressed something on the lock.
  func happened(_ member: Int, _ event: PhoneEvent, at now: Date) async
  func send(_ member: Int, _ command: LockCommand, at now: Date) async
}

public typealias MakeCircle = @Sendable ([Person], PostRoom, [RecordingOutbox]) -> any Circle

/// Runs each group twice. Everything anyone does on purpose is the same both times. The second time,
/// the others are also up at night: unlocking, skipping, looking and reading. Nothing that reaches
/// phone 0, or leaves any phone, may differ.
public enum Circles {
  public static func run(
    _ count: Int, nights: Int = 4, also: [Int] = [], circle: MakeCircle
  ) async -> [Violation] {
    var faults = Faults()
    for number in Array(0..<count) + also.filter({ $0 >= count }) {
      faults.seed = number
      let members = members(number)
      let quiet = await watch(members, number, nights: nights, restless: false, circle, &faults)
      let restless = await watch(members, number, nights: nights, restless: true, circle, &faults)
      guard quiet.lines != restless.lines else { continue }
      let differ = zip(quiet.lines, restless.lines).first { $0.0 != $0.1 }
      let extra = quiet.lines.count > restless.lines.count ? quiet : restless
      faults.add(
        .friendAwake, "group \(number)", quiet.start,
        differ.map { "asleep: \($0.0) | up: \($0.1)" }
          ?? "only one of the two has: \(extra.lines[min(quiet.lines.count, restless.lines.count)])"
      )
    }
    return faults.all
  }

  /// 2 to 6 people, in up to 6 time zones.
  static func members(_ number: Int) -> [Person] {
    var dice = Dice(seed: UInt64(number) &* 101 &+ 3)
    let zones = [
      "America/Toronto", "Europe/London", "Asia/Kolkata", "America/Vancouver", "Asia/Tokyo",
      "Australia/Sydney",
    ]
    let first = dice.roll(zones.count)
    return (0..<(2 + number % 5)).map { n in
      var person = People.all[dice.roll(People.all.count)]
      person.timeZone = zones[(first + n) % zones.count]
      return person
    }
  }

  private static func watch(
    _ members: [Person], _ number: Int, nights: Int, restless: Bool, _ make: MakeCircle,
    _ faults: inout Faults
  ) async -> (start: Date, lines: [String]) {
    var dice = Dice(seed: UInt64(number) &* 17 &+ 5)
    var night = Night(year: 2026, month: 10, day: 24)
    if number.isMultiple(of: 2) { night = Night(year: 2027, month: 3, day: 26) }
    let room = PostRoom()
    let outboxes = members.map { _ in RecordingOutbox() }
    let group = make(members, room, outboxes)
    let steps = script(members, night, nights: nights, restless: restless, &dice)
    guard let start = steps.first?.at else { return (.distantPast, []) }
    room.set(now: start)
    await group.meet(at: start)
    var lines: [String] = []
    for step in steps {
      room.set(now: step.at)
      for outbox in outboxes { outbox.set(now: step.at) }
      if case .look = step.what {
      } else {
        faults.step("\(step.at.ISO8601Format()) phone \(step.member) \(step.what)")
      }
      switch step.what {
      case .event(let event): await group.happened(step.member, event, at: step.at)
      case .lock(let command): await group.send(step.member, command, at: step.at)
      case .friends(let command):
        _ = await group.friends(step.member).send(command, at: step.at)
      case .glance:
        let part = group.friends(step.member)
        _ = part.friends(at: step.at)
        _ = part.note(at: step.at)
      case .look:
        // Phone 0 collects what's waiting, as iPhone would wake it, and is read.
        await group.happened(0, .woke, at: step.at)
        see(
          group.friends(0), at: step.at, night: members[0], group: number, into: &lines,
          &faults)
      }
    }
    lines += outboxes[0].deliveries.map {
      "reminder \($0.message.id) at \($0.when.ISO8601Format()) sound \($0.sound): \($0.message.title.text)"
    }
    for left in room.left {
      let hour = members[left.from].calendar.component(.hour, from: left.at)
      if hour < Numbers.quietUntilHour {
        faults.add(
          .sentAtNight, "group \(number)", left.at,
          "\(members[left.from].id) in \(members[left.from].timeZone) sent at \(hour) o'clock")
      }
    }
    lines += room.left.map {
      "\($0.at.ISO8601Format()) left in \($0.box), shows \($0.shows), \($0.length) bytes"
    }
    var mine = Faults()
    var sent = SentWatch()
    sent.see(
      outboxes[0].deliveries, upTo: .distantFuture, lock: { _ in nil },
      situation: members[0].situation, calendar: members[0].calendar, who: "group \(number)", &mine)
    for fault in mine.all where fault.rule == .tooManyFromFriends {
      faults.add(fault.rule, fault.who, fault.at, fault.what)
    }
    return (start, lines)
  }

  private static func see(
    _ part: any FriendsPart, at now: Date, night me: Person, group: Int, into lines: inout [String],
    _ faults: inout Faults
  ) {
    let time = now.ISO8601Format()
    for friend in part.friends(at: now) {
      let window = part.window(of: friend, at: now)
      lines.append("\(time) \(friend.name): \(friend) \(window.hour) light \(window.lightIsOn)")
      guard let zone = friend.timeZone.flatMap(TimeZone.init(identifier:)) else { continue }
      var there = me.calendar
      there.timeZone = zone
      if there.component(.hour, from: now) < 5, window.hour != .night || window.lightIsOn {
        faults.add(
          .friendAwake, "group \(group)", now,
          "\(friend.name)'s window is \(window.hour), light \(window.lightIsOn), in their night")
      }
    }
    if let note = part.note(at: now) {
      lines.append("\(time) note \(note.1) from \(note.from.name)")
    }
  }

  private struct Step {
    enum What {
      case event(PhoneEvent)
      case lock(LockCommand)
      case friends(FriendCommand)
      /// They look at their friends' windows.
      case glance
      case look
    }
    let at: Date
    let member: Int
    let what: What
  }

  private static func script(
    _ members: [Person], _ first: Night, nights: Int, restless: Bool, _ dice: inout Dice
  ) -> [Step] {
    var steps: [Step] = []
    var more: [Step] = []
    for n in 0..<nights {
      for (member, person) in members.enumerated() {
        let calendar = person.calendar
        let night = first.adding(n, in: calendar)
        let lock = person.asleep.adding(-30).rounded(to: 10)
        guard let locks = night.date(at: lock, in: calendar),
          let wakes = night.date(at: person.awake, in: calendar)
        else { continue }
        func add(_ at: Date, _ what: Step.What) {
          steps.append(Step(at: at, member: member, what: what))
        }
        add(locks.addingTimeInterval(-3600), .event(.opened))
        if dice.chance(400) {
          let to = dice.roll(members.count)
          let note: Note = dice.pick([.goodnight, .goToBed, .talkTomorrow, .bigDay])
          if to != member {
            add(locks.addingTimeInterval(-1800), .friends(.send(note, to: friendID(to))))
          }
        }
        // Someone presses send in the small hours. It has to wait.
        if dice.chance(300), let late = night.date(at: .init(1 + dice.roll(3)), in: calendar) {
          let to = (member + 1) % members.count
          add(late, .friends(.send(.talkTomorrow, to: friendID(to))))
        }
        add(locks, .event(.woke))
        add(wakes.addingTimeInterval(1), .event(.woke))
        add(wakes.addingTimeInterval(1200), .event(.opened))
        // Only in the second run, and never phone 0: what would show that someone is up.
        let up = locks.addingTimeInterval(600 + Double(dice.roll(240)) * 60)
        let what: LockCommand = dice.pick([
          .unlock(.urgent), .unlock(.fiveMinutes), .imUp, .skipTonight, .pause(.chosen, until: nil),
        ])
        guard member != 0, restless else { continue }
        more.append(Step(at: up, member: member, what: .event(.opened)))
        more.append(Step(at: up.addingTimeInterval(5), member: member, what: .glance))
        more.append(Step(at: up.addingTimeInterval(60), member: member, what: .lock(what)))
      }
    }
    // Phone 0 is read every 30 minutes, at the same moments both times.
    guard let start = steps.map(\.at).min(), let end = steps.map(\.at).max() else { return [] }
    var at = start
    while at <= end.addingTimeInterval(3600) {
      steps.append(Step(at: at, member: 0, what: .look))
      at = at.addingTimeInterval(1800)
    }
    return (steps + more).sorted { ($0.at, $0.member) < ($1.at, $1.member) }
  }

  /// The id phone `member` is known by on every other phone.
  public static func friendID(_ member: Int) -> UUID {
    UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(member + 1)))
  }
}
