import Foundation
import Promises
import Testing

@testable import LockRules

extension MadeUpLife {
  /// What the lock says it would do, when it can know: the program isn't stopped and there's room.
  mutating func saidBefore(_ command: LockCommand?) -> LockAnswer? {
    guard asksFirst, let command, lived.phone.steps == nil, lived.phone.canWrite else { return nil }
    let phone = lived.phone
    let (data, timers, shut) = (phone.data, Set(phone.timers.keys), phone.shut)
    let end = phone.spare?.until
    let said = lived.run.would(command, id: UUID(), at: lived.now)
    if phone.data != data || Set(phone.timers.keys) != timers || phone.shut != shut
      || phone.spare?.until != end
    {
      wrong = "asking about \(command) changed something"
    }
    return said
  }
}

/// Asking first and then doing always agree.
struct WouldTests {
  /// `ASKS=1000` for more.
  static let people = LifeTests.environment["ASKS"].flatMap { Int($0) } ?? 40

  /// On phones that do as Apple says: nobody can know what iPhone will refuse.
  @Test(arguments: 0..<10) func whatItSaysIsWhatItDoes(group: Int) throws {
    for number in stride(from: group, to: Self.people, by: 10) {
      var life = try MadeUpLife(number * 2)
      life.asksFirst = true
      try life.live(nights: 20)
      if let wrong = life.wrong { Issue.record("person \(number * 2): \(wrong)\n\(life.told)") }
    }
  }

  /// From any moment of a life, the next lock is the one that then comes, and not a minute sooner.
  @Test(arguments: 0..<20) func theNextLockIsTheOneThatComes(group: Int) throws {
    for number in stride(from: group, to: Self.people * 2, by: 20) {
      var life = try MadeUpLife(number * 2)
      for _ in 0..<6 {
        try life.live(nights: 1)
        let status = life.lived.status
        guard life.wrong == nil, life.lived.phone.access == .allowed, !status.state.isBroken,
          !life.lived.book.seen.contains(where: { !$0.isInside })
        else { continue }
        let phone = Lived(copying: life.lived)
        // They'd stand still from here on, and the clock would seem to be set every minute.
        phone.phone.ticks = nil
        phone.ask(nil)
        let (before, next) = (phone.locks, phone.status.next)
        #expect(status.next == next, "person \(number * 2)")
        guard let next, next.starts < phone.now + 2 * 86_400 else { continue }
        var early: Date?
        while phone.now < next.starts - 60 {
          phone.use(to: phone.now + 60)
          if phone.isShut, !phone.locks.isSubset(of: before) { early = early ?? phone.now }
        }
        phone.use(to: next.starts + 61)
        let came = phone.locks.subtracting(before)
        #expect(early == nil, "person \(number * 2): \(next) came at \(early as Any)\n\(life.told)")
        #expect(
          phone.isShut && came.contains { $0.unlock == next.ends },
          "person \(number * 2): \(next), and \(came)\n\(phone.status)\n\(life.told)")
      }
    }
  }

  private func study(_ lived: Lived, _ from: TimeOfDay, _ to: TimeOfDay) -> UUID {
    let id = UUID()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: id, name: "Study", weekdays: Set(1...7), from: from, to: to)))
    return id
  }

  @Test func theNextLockIsOfAnyKind() throws {
    let lived = try Lived.setUp()
    let id = study(lived, .init(15), .init(16))
    #expect(
      lived.status.next
        == NextLock(
          starts: try lived.date(7, 15), ends: try lived.date(7, 16), daytime: id, name: "Study"))
    lived.use(to: try lived.date(7, 15, 30))
    #expect(lived.status.next?.starts == (try lived.date(7, 23, 10)))
    #expect(lived.status.next?.daytime == nil)
  }

  /// Apps are open for 5 minutes, and a daytime lock begins in them.
  @Test func itStartsWhenTheFiveMinutesAreOver() throws {
    let lived = try Lived.setUp()
    _ = study(lived, .init(7), .init(8))
    lived.use(to: try lived.date(8, 6, 57))
    #expect(lived.would(.unlock(.urgent)).status.next?.starts == lived.now + 300)
    #expect(lived.isShut)
    lived.send(.unlock(.urgent))
    #expect(lived.status.next?.starts == lived.now + 300)
  }

  /// New times saved in a daytime lock are tonight's already. Saved at night they wait until it's over.
  @Test func newTimesSavedInALockCount() throws {
    let lived = try Lived.setUp()
    _ = study(lived, .init(15), .init(16))
    lived.use(to: try lived.date(7, 15, 30))
    let new = LockCommand.setUsual(UsualHours(every: .init(lock: .init(22), unlock: .init(7))))
    let said = lived.would(new)
    #expect(said.refusal == nil && !said.isFromMorning)
    #expect(said.status.next?.starts == (try lived.date(7, 22)))
    #expect(said.status.span?.unlock == (try lived.date(7, 16)))
    lived.use(to: try lived.date(8, 1))
    #expect(lived.would(new).isFromMorning)
    // The daytime lock comes before the new time does.
    #expect(lived.would(new).status.next?.starts == (try lived.date(8, 15)))
    lived.send(new)
    lived.use(to: try lived.date(8, 16, 30))
    #expect(lived.status.next?.starts == (try lived.date(8, 22)))
  }

  @Test func pausedForGoodNothingIsNext() throws {
    let lived = try Lived.setUp()
    lived.send(.pause(.chosen, until: nil))
    #expect(lived.status.next == nil)
    let on = lived.would(.resume)
    #expect(on.status.next?.starts == (try lived.date(7, 23, 10)))
    #expect(lived.status.next == nil)
  }

  /// iPhone refused a daytime lock's timer: that lock isn't promised, and the night comes as ever.
  @Test func aRefusedDaytimeLockTakesNoNightAway() throws {
    let lived = try Lived.setUp()
    lived.phone.refuses = { $0.name.hasPrefix("day.") }
    _ = study(lived, .init(15), .init(16))
    #expect(lived.status.state == .open)
    #expect(lived.status.next?.starts == (try lived.date(7, 23, 10)))
    lived.use(to: try lived.date(7, 23, 30))
    #expect(lived.isShut)
  }

  /// Ending an early lock goes back to tonight being skipped, so the next one is tomorrow's.
  @Test func anEarlyLockOverASkipEndsUntilTomorrow() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 20))
    lived.send(.skipTonight)
    lived.use(to: try lived.date(7, 22))
    lived.send(.lockNow(from: .siri))
    lived.use(to: try lived.date(7, 22, 5))
    guard case .locked(let locked) = lived.status.state else {
      Issue.record("not locked")
      return
    }
    #expect(locked.locksAgain == (try lived.date(8, 23, 10)))
    lived.send(.endEarlyLock)
    lived.use(to: try lived.date(8, 23, 9))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 23, 11))
    #expect(lived.isShut)
  }

  /// A page asks this while it's being drawn, also after a year of nights.
  @Test func askingIsQuick() throws {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data(repeating: 7, count: 20_000), count: 40)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    _ = study(lived, .init(15), .init(16))
    for _ in 0..<365 {
      lived.now += 86_400 - 3600
      for _ in 0..<4 { lived.use(to: lived.now + 900) }
    }
    let clock = ContinuousClock()
    let took = (0..<20).map { _ in clock.measure { _ = lived.would(.unlock(.fiveMinutes)) } }
    let middle = took.sorted()[10]
    print("ASKED in \(middle), the slowest \(took.max() ?? middle)")
    #expect(middle < .milliseconds(50))
  }

  // MARK: Two that must always hold

  /// "Skip tonight", said away from home before the lock time or after it, lasts the night wherever they
  /// go.
  @Test(arguments: [5, 30]) func aSkipLastsTheNight(minute: Int) throws {
    let lived = try Lived.setUp()
    let home = SavedPlace(
      id: UUID(), name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)
    lived.send(.savePlace(home))
    lived.send(.setRules(NightRules(unlocksAWeek: 3, onlyAtHome: true)))
    lived.phone.places = [home.id: false]
    lived.use(to: try lived.date(7, 23, minute))
    #expect(lived.send(.skipTonight)?.refusal == nil)
    for isInside in [true, false, true] {
      lived.phone.places = [home.id: isInside]
      lived.now += 900
      lived.ask(nil, .place)
      #expect(!lived.isShut)
    }
    lived.use(to: try lived.date(8, 6))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 23, 30))
    #expect(lived.isShut)
  }

  enum Lost: CaseIterable { case unreadable, gone }

  @Test(arguments: Lost.allCases, [false, true])
  func theyCanAlwaysChooseAgain(lost: Lost, onIPhone: Bool) throws {
    let lived = Lived(onIPhone: onIPhone)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    switch lost {
    case .unreadable: lived.phone.saved = .unreadable
    case .gone: (lived.phone.saved, lived.phone.hadOne) = (.nothing, true)
    }
    lived.ask(nil)
    let again = LockCommand.choose(AppChoice(data: Data([2]), count: 3))
    #expect(lived.would(again).refusal == nil)
    #expect(lived.send(again)?.refusal == nil)
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))))
    lived.use(to: try lived.date(7, 23, 5))
    #expect(lived.isShut && lived.status.apps == 3)
  }

  /// The file is lost while apps are shut. Every way on from there works.
  enum Out: CaseIterable { case urgent, stopLocking, theEnd }
  @Test(arguments: Lost.allCases, Out.allCases)
  func nobodyIsStuckInALockWhoseFileIsLost(lost: Lost, out: Out) throws {
    for onIPhone in [false, true] {
      let lived = Lived(onIPhone: onIPhone)
      try lived.go(7, 14)
      lived.begin()
      lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
      lived.use(to: try lived.date(8, 1))
      switch lost {
      case .unreadable: lived.phone.saved = .unreadable
      case .gone: (lived.phone.saved, lived.phone.hadOne) = (.nothing, true)
      }
      lived.ask(nil)
      #expect(lived.isShut && lived.status.isLocked)
      let again = LockCommand.choose(AppChoice(data: Data([2]), count: 3))
      #expect(lived.would(again).refusal == .readOnly && lived.send(again)?.refusal == .readOnly)
      switch out {
      case .urgent: #expect(lived.send(.unlock(.urgent))?.refusal == nil)
      case .stopLocking:
        let stop = LockCommand.pause(.chosen, until: nil)
        #expect(lived.would(stop).refusal == nil)
        #expect(lived.send(stop)?.refusal == nil)
      case .theEnd:
        lived.use(to: try lived.date(8, 6, 59))
        #expect(lived.isShut)
        lived.use(to: try lived.date(8, 7, 1))
      }
      #expect(!lived.isShut)
      #expect(lived.send(again)?.refusal == nil)
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))))
      #expect(!lived.isShut)
      lived.use(to: try lived.date(8, 23, 5))
      // "Stop locking" goes on until they turn it on again.
      #expect(lived.isShut == (out != .stopLocking))
      guard out == .stopLocking else { continue }
      lived.send(.resume)
      lived.use(to: try lived.date(9, 23, 5))
      #expect(lived.isShut)
    }
  }

  /// A file that can't be opened now is left alone by everything else: it may be fine in a minute.
  @Test func onlyChoosingAgainPutsItAside() throws {
    let lived = try Lived.setUp()
    lived.phone.saved = .unreadable
    for command in [LockCommand.skipTonight, .lockNow(from: .app), .resume] { lived.send(command) }
    lived.ask(nil)
    lived.send(.choose(AppChoice(data: Data([2]), count: 3)), .tap)
    lived.phone.saved = .book
    #expect(lived.book.usual != nil && lived.book.nightChoice.count == 6)
  }
}

extension LockState {
  fileprivate var isBroken: Bool { if case .broken = self { true } else { false } }
}

extension Lived {
  func would(_ command: LockCommand) -> LockAnswer { run.would(command, id: newID(), at: now) }
  fileprivate var locks: Set<Span> {
    Set([book.night?.span].compactMap { $0 } + book.daytimeOn.map(\.span))
  }
}
