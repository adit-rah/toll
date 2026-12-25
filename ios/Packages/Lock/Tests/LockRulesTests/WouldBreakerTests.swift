import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// What the lock says it would do and which lock comes next, against what then happens.
struct WouldBreakerTests {
  private let study = UUID()

  private func commands(at now: Date, _ lived: Lived, _ dice: inout Dice) -> [LockCommand] {
    let next = lived.status.span ?? Span(lock: now + 3600, unlock: now + 36_000)
    let by = Double(Int.random(in: -90...90, using: &dice)) * 60
    let from = Int.random(in: 0..<144, using: &dice) * 10
    let long = Int.random(in: 2..<40, using: &dice) * 10
    let id = lived.book.daytime.first?.id ?? study
    return [
      .lockNow(from: .app), .undo(from: .app), .endEarlyLock, .lockLater(next.lock + by),
      .turnIn(next.lock + by, with: study),
      .tonight(Span(lock: next.lock + by, unlock: next.unlock - 1800)), .skipTonight,
      .useUsualTonight, .unlock(.urgent), .unlock(.fiveMinutes), .keepLocked, .lockAgain, .imUp,
      .unlockForHelp, .unskipDaytime(id),
      .pause(.chosen, until: nil), .pause(.ill, until: next.lock + by),
      .pause(.ill, until: now + Double(Int.random(in: 1...6000, using: &dice)) * 60), .resume,
      .setUsual(
        UsualHours(
          every: .init(lock: .init(minutes: from), unlock: .init(minutes: (from + 480) % 1440)))),
      .setRules(NightRules(unlocksAWeek: 1)), .setRules(NightRules(onlyAtHome: true)),
      .saveDaytime(
        DaytimeLock(
          id: study, name: "", weekdays: Set(1...7), from: .init(minutes: from),
          to: .init(minutes: (from + long) % 1440))),
      .skipDaytimeToday(id), .deleteDaytime(id),
      .choose(AppChoice(data: Data([5]), count: 5)),
      .choose(AppChoice(data: Data([6]), count: 2), for: id),
      .choose(AppChoice()), .deleteEverything,
    ]
  }

  /// A moment of someone's life, with a few commands on top of each other.
  private func moment(
    _ seed: Int, onIPhone: Bool = false, clocksChange: Bool = false, _ dice: inout Dice
  ) throws -> Lived {
    var life = try MadeUpLife(seed, onIPhone: onIPhone, clocksChange: clocksChange)
    try life.live(nights: clocksChange ? 3 : 2)
    let lived = life.lived
    (lived.phone.refuses, lived.phone.steps, lived.phone.canWrite) = ({ _ in false }, nil, true)
    for _ in 0..<Int.random(in: 0..<4, using: &dice) {
      let all = commands(at: lived.now, lived, &dice).dropLast()
      lived.send(try #require(all.randomElement(using: &dice)))
      lived.use(to: lived.now + Double(Int.random(in: 0..<200, using: &dice)) * 60)
    }
    return lived
  }

  private func files(_ lived: Lived) -> String {
    let phone = lived.phone
    let own = (phone as? MadeUpIPhone).map {
      "\($0.files.count) \($0.files.values.map(\.hashValue).sorted()) \($0.shields.keys.sorted())"
    }
    return "\(phone.timers.keys.sorted()) \(phone.shut) \(phone.oldShut) \(phone.mark) \(own ?? "")"
  }

  /// Every command, asked and then done, from the same moment. Sometimes another one, or a step of the
  /// clock, came just before.
  @Test(arguments: 0..<60) func whatItSaysItDoes(seed: Int) throws {
    var dice = Dice(seed: UInt64(seed) &+ 9000)
    let start = try moment(seed, onIPhone: seed % 6 == 0, clocksChange: seed % 5 == 1, &dice)
    if seed % 3 == 0 {
      start.now += Double(Int.random(in: -300...300, using: &dice)) * 60
    }
    if seed % 7 == 0 { start.calendar.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo")) }
    for command in commands(at: start.now, start, &dice) {
      let lived = Lived(copying: start)
      let (before, was) = (files(lived), lived.book)
      let said = lived.would(command)
      #expect(files(lived) == before && lived.book == was, "asking about \(command)")
      let refused = Set(lived.book.timers.refused)
      let answer = lived.send(command)
      if !refused.isEmpty { continue }
      let isSame = said == answer
      #expect(isSame, "\(seed) \(command): said \(said), did \(answer as Any)")
    }
  }

  /// Walks on by the minute until something locks that wasn't on.
  private func nextOne(_ lived: Lived, within days: Double) -> Date? {
    func locks() -> Set<Span> {
      Set([lived.book.night?.span].compactMap { $0 } + lived.book.daytimeOn.map(\.span))
    }
    let before = locks()
    let end = lived.now + days * 86_400
    while lived.now < end {
      lived.use(to: lived.now + 60)
      if lived.isShut, !locks().isSubset(of: before) { return lived.now }
    }
    return nil
  }

  /// From any moment, also around the nights the clocks change and just after a flight.
  @Test(arguments: 80..<200) func theNextOneComes(seed: Int) throws {
    var dice = Dice(seed: UInt64(seed) &+ 100)
    let lived = try moment(2 * seed, clocksChange: seed % 2 == 0, &dice)
    if seed % 5 == 0 {
      let zone = try #require(MadeUpLife.places.randomElement(using: &dice))
      lived.calendar.timeZone = try #require(TimeZone(identifier: zone))
    }
    lived.phone.places = [:]
    lived.phone.ticks = nil
    lived.ask(nil)
    let status = lived.status
    if lived.book.seen.contains(where: { !$0.isInside }) { return }
    let (from, book) = (lived.now, lived.book)
    let came = nextOne(lived, within: 2)
    let soon = status.next.flatMap { $0.starts < from + 2 * 86_400 - 120 ? $0.starts : nil }
    if let came, let soon {
      #expect(
        abs(came.timeIntervalSince(soon)) <= 61, "\(seed): \(soon), came \(came) from \(from)")
    } else if let next = status.next, came != nil || soon != nil {
      #expect(
        came.map { abs($0.timeIntervalSince(next.starts)) <= 61 } == true,
        "\(seed): \(next), came \(came as Any), \(status.state) from \(from)")
    } else {
      #expect(
        came == nil && soon == nil,
        "\(seed): \(status.next as Any), came \(came as Any), \(status.state) from \(from) \(book.tonight as Any) \(book.pause as Any)"
      )
    }
  }

  /// iPhone keeps refusing the same timers. A lock that's promised comes, and a night that won't is
  /// told.
  @Test(arguments: 0..<80) func refusedTimersAreTold(seed: Int) throws {
    var dice = Dice(seed: UInt64(seed) &+ 500)
    let lived = try Lived.setUp()
    let from = Int.random(in: 0..<24, using: &dice)
    let kinds = ["day.", "daycheck.", "night.", "check.", "midday", "end.", "tonight.", "relock."]
    let refused = Set(kinds.filter { _ in Int.random(in: 0..<3, using: &dice) == 0 })
    lived.phone.refuses = { timer in refused.contains { timer.name.hasPrefix($0) } }
    lived.send(
      .saveDaytime(
        DaytimeLock(
          id: study, name: "", weekdays: Set(1...7), from: .init(from),
          to: .init((from + Int.random(in: 1..<9, using: &dice)) % 24))))
    // The night's timers are asked for again under a refusal too.
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))))
    lived.use(to: lived.now + Double(Int.random(in: 0..<1440, using: &dice)) * 60)
    lived.ask(nil)
    let status = lived.status
    let came = nextOne(lived, within: 1.5)
    let told =
      "\(seed) \(refused.sorted()) from \(from): \(status.state), \(status.next as Any), came \(came as Any)"
    if case .broken = status.state { return }
    if let next = status.next {
      #expect(came.map { abs($0.timeIntervalSince(next.starts)) <= 61 } == true, "\(told)")
    } else {
      #expect(status.state != .open, "\(told)")
    }
  }

  /// Only the second timer at a daytime lock's end is refused. The lock still comes.
  @Test func aLockThatComesIsNext() throws {
    let lived = try Lived.setUp()
    lived.phone.refuses = { $0.name.hasPrefix("daycheck.") }
    lived.send(
      .saveDaytime(
        DaytimeLock(
          id: study, name: "", weekdays: Set(1...7), from: .init(16), to: .init(17))))
    let next = lived.status.next
    lived.use(to: try lived.date(7, 16, 1))
    #expect(lived.isShut == (next?.starts == (try lived.date(7, 16))), "\(next as Any)")
  }

  /// Tonight's lock is skipped, and then they move to sleeping in the morning. The skip is over by then.
  @Test func newHoursAfterASkip() throws {
    let lived = try Lived.setUp()
    lived.send(.skipTonight)
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(9), unlock: .init(17)))))
    let next = lived.status.next
    lived.use(to: try lived.date(8, 9, 1))
    #expect(lived.isShut == (next?.starts == (try lived.date(8, 9))), "\(next as Any)")
  }

  /// The shortest lock there is, and a timer that calls a second after its time.
  @Test(arguments: [0.0, 1]) func theShortestLockComes(late: Double) throws {
    let lived = try Lived.setUp()
    let answer = lived.send(
      .saveDaytime(
        DaytimeLock(
          id: study, name: "", weekdays: Set(1...7), from: .init(16), to: .init(16, 15))))
    #expect(answer?.refusal == nil && lived.status.next?.daytime == study)
    lived.now = try lived.date(7, 16) + late
    lived.hear()
    #expect(lived.isShut)
  }

  // MARK: A lost file

  private func locked() throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    return (lived, try #require(lived.phone as? MadeUpIPhone))
  }

  /// The file can't be opened for a moment and the disk is full. They choose apps, and that's refused.
  /// Later both are over.
  @Test func aRefusedChoiceLosesNoFile() throws {
    let (lived, phone) = try locked()
    (phone.saved, phone.canWrite) = (.unreadable, false)
    let answer = lived.send(.choose(AppChoice(data: Data([2]), count: 3)))
    #expect(answer?.refusal != nil)
    (phone.saved, phone.canWrite) = (.book, true)
    lived.ask(nil)
    #expect(lived.book.usual != nil && lived.book.nightChoice.count == 6)
  }

  /// "Stop locking" with no file and no room for a new one.
  @Test(arguments: [false, true]) func stopLockingOnAFullDisk(isGone: Bool) throws {
    let (lived, phone) = try locked()
    lived.use(to: try lived.date(8, 1))
    if isGone { (phone.saved, phone.hadOne) = (.nothing, true) } else { phone.saved = .unreadable }
    phone.canWrite = false
    lived.ask(nil)
    let answer = lived.send(.pause(.chosen, until: nil))
    #expect(lived.isShut == (answer?.refusal != nil), "\(answer as Any)")
    lived.use(to: try lived.date(8, 7, 2))
    #expect(!lived.isShut)
  }

  // MARK: How long it takes

  @Test func howLongAskingTakes() throws {
    let (lived, _) = try locked()
    for from in [9, 13, 17] {
      let id = UUID()
      lived.send(
        .saveDaytime(
          DaytimeLock(
            id: id, name: "", weekdays: Set(1...7), from: .init(from), to: .init(from + 2))))
      lived.send(.choose(AppChoice(data: Data(repeating: 7, count: 20_000), count: 40), for: id))
    }
    lived.send(.choose(AppChoice(data: Data(repeating: 7, count: 20_000), count: 40)))
    for day in 0..<365 {
      lived.now += 86_400 - 3600
      for _ in 0..<4 { lived.use(to: lived.now + 900) }
      if day % 9 == 0 { lived.send(.unlock(.fiveMinutes)) }
    }
    let clock = ContinuousClock()
    for command in [LockCommand.keepLocked, .unlock(.fiveMinutes), .pause(.chosen, until: nil)] {
      let ask = (0..<20).map { _ in clock.measure { _ = lived.would(command) } }.sorted()
      print("TIME would \(command): \(ask[10]), slowest \(ask[19])")
    }
    let run = clock.measure { lived.send(.pause(.chosen, until: nil)) }
    let look = (0..<20).map { _ in clock.measure { _ = lived.status } }.sorted()
    let bare = (0..<20).map { _ in clock.measure { _ = lived.phone.peek() } }.sorted()
    print(
      "TIME paused: status \(look[10]), slowest \(look[19]), reading alone \(bare[10]), really doing \(run)"
    )
  }
}
