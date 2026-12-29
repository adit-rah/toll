import Foundation
import Promises
import Testing

@testable import LockRules

/// A late command, and then the phone is used until the next noon with only iPhone's timers to wake the lock.
struct LateLifeBreakerTests {
  static let id = UUID()
  private static func number(_ name: String) -> Int? {
    ProcessInfo.processInfo.environment[name].flatMap { Int($0) }
  }
  /// One in so many of all commands at each moment, from the `FROM`th on. All of them are 20 minutes of a
  /// processor's time, so before a merge several machines share them (`ios.yml`), each with its own `FROM`.
  static let every = number("EVERY") ?? 12
  static let from = number("FROM") ?? 0
  static func lived() throws -> Lived {
    let lived = try Lived.setUp()
    for (id, from, to) in [
      (id, TimeOfDay(16), TimeOfDay(17)), (UUID(), TimeOfDay(6, 30), TimeOfDay(9)),
    ] {
      lived.send(
        .saveDaytime(DaytimeLock(id: id, name: "", weekdays: Set(1...7), from: from, to: to)))
    }
    lived.phone.ticks = Ticks(boot: "0", seconds: 1e6)
    lived.ask(nil)
    return lived
  }
  /// Time goes by, asleep or not.
  static func go(_ lived: Lived, _ seconds: TimeInterval) {
    lived.now += seconds
    lived.phone.ticks?.seconds += seconds
    lived.hear()
  }
  static func use(_ lived: Lived, for seconds: TimeInterval) {
    var left = seconds
    while left > 0 {
      // On the minute, and by tens of minutes when it's long.
      let grid: TimeInterval = left > 1200 ? 600 : 60
      let next = min(
        left, grid - lived.now.timeIntervalSince1970.truncatingRemainder(dividingBy: grid))
      go(lived, next)
      left -= next
    }
  }

  enum Moment: CaseIterable {
    case beforeDay, inDay, early, beforeNight, night, waiting, open, morning, beforeUnlock
  }
  enum Change: CaseIterable {
    case none, east, west, tenOn, nineOn, tenBack, hourBack, threeBack, dayBack
  }

  static func start(_ moment: Moment) throws -> Lived {
    let lived = try lived()
    let (day, hour, minute, first): (Int, Int, Int, LockCommand?) =
      switch moment {
      case .beforeDay: (7, 15, 59, nil)
      case .inDay: (7, 16, 30, nil)
      case .early: (7, 21, 0, .lockNow(from: .app))
      case .beforeNight: (7, 23, 9, nil)
      case .night: (7, 23, 40, nil)
      case .waiting: (7, 23, 40, .unlock(.fiveMinutes))
      case .open: (7, 23, 40, .unlock(.urgent))
      case .morning: (8, 6, 20, nil)
      case .beforeUnlock: (8, 6, 59, nil)
      }
    use(lived, for: try lived.date(day, hour, minute).timeIntervalSince(lived.now))
    if let first { lived.send(first) }
    go(lived, first == nil ? 50 : 4)
    return lived
  }
  static func change(_ lived: Lived, _ change: Change) {
    let by: TimeInterval =
      switch change {
      case .none: 0
      case .east, .west: 0
      case .tenOn: 600
      case .nineOn: 32_400
      case .tenBack: -600
      case .hourBack: -3660
      case .threeBack: -10_800
      case .dayBack: -86_400
      }
    if change == .east { lived.calendar.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt }
    if change == .west {
      lived.calendar.timeZone = TimeZone(identifier: "America/Vancouver") ?? .gmt
    }
    lived.now += by
    lived.hear()
  }
  static func commands(at now: Date) -> [LockCommand] {
    [
      .lockNow(from: .app), .endEarlyLock, .undo(from: .app), .undo(from: .widget), .skipTonight,
      .useUsualTonight, .lockLater(now + 3600), .turnIn(now + 1800, with: id),
      .tonight(Span(lock: now + 1800, unlock: now + 9 * 3600)), .unlock(.urgent),
      .unlock(.fiveMinutes), .unlockForHelp, .imUp, .lockAgain, .keepLocked,
      .pause(.away, until: nil), .pause(.away, until: now + 7200), .resume, .skipDaytimeToday(id),
      .unskipDaytime(id), .setRules(NightRules(unlocksAWeek: 1)),
      .setUsual(UsualHours(every: .init(lock: .init(22, 30), unlock: .init(6, 30)))),
      .setUsual(UsualHours(every: .init(lock: .init(1), unlock: .init(11)))),
      .choose(AppChoice(data: Data([9]), count: 2)), .deleteDaytime(id),
    ]
  }

  static func broken(_ lived: Lived) -> String? {
    if let wrong = lived.broken() { return wrong }
    let ends =
      [lived.book.night?.span.unlock].compactMap { $0 } + lived.book.daytimeOn.map(\.span.unlock)
    if lived.isShut, let end = ends.max(), end.timeIntervalSince(lived.now) > 14 * 3600 {
      return "too long"
    }
    return nil
  }
  /// Nothing but iPhone's calls changes anything, so all of it is looked at after those.
  static func lives(_ lived: Lived) -> String? {
    var gone: TimeInterval = 0
    var hasChanged = true
    var (end, again): (Date?, Date?) = (nil, nil)
    while gone < 30 * 3600 {
      if hasChanged {
        if let what = broken(lived) { return "\(what), \(Int(gone)) s later" }
        let book = lived.book
        let spans = [book.night?.span].compactMap { $0 } + book.daytimeOn.map(\.span)
        end = lived.isShut ? spans.map(\.unlock).max() : nil
        again = !lived.isShut && book.isHolding ? book.unlock?.locksAgain : nil
      }
      if let end, lived.now >= end { return "held past the end, \(Int(gone)) s later" }
      if let again, lived.now >= again + 60 { return "open past its time, \(Int(gone)) s later" }
      let grid: TimeInterval = gone < 900 ? 60 : 600
      let next = grid - lived.now.timeIntervalSince1970.truncatingRemainder(dividingBy: grid)
      lived.now += next
      lived.phone.ticks?.seconds += next
      gone += next
      hasChanged = false
      for _ in 0..<10 {
        let calls = lived.phone.calls(at: lived.now)
        if calls.isEmpty { break }
        hasChanged = true
        for call in calls { lived.run.wake(call, id: UUID(), at: lived.now) }
      }
    }
    return nil
  }
  private static func left(_ lived: Lived) -> String {
    let file = lived.phone.data.map { String(decoding: $0, as: UTF8.self) } ?? ""
    let ids = try? Regex("[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}")
    return
      "\(lived.now) \(lived.phone.shut.count) \(ids.map { file.replacing($0, with: "") } ?? file)"
  }

  @Test(arguments: Moment.allCases, Change.allCases)
  func untilTheNextNoon(moment: Moment, change: Change) throws {
    let start = try Self.start(moment)
    let words = Self.commands(at: start.now)
    var (lives, turnNumber) = (
      0,
      (Moment.allCases.firstIndex(of: moment) ?? 0) + (Change.allCases.firstIndex(of: change) ?? 0)
    )
    var wrong: [String: (Int, String)] = [:]
    for wait in [2, 61, 299, 359, 600, 3700, 8 * 3600, 14 * 3600] as [TimeInterval] {
      let turn = Lived(copying: start)
      Self.use(turn, for: wait / 2)
      Self.change(turn, change)
      Self.use(turn, for: wait / 2)
      var known: Set<String> = []
      turnNumber += 1
      for (index, command) in words.enumerated()
      where (index + turnNumber + Self.from) % Self.every == 0 {
        let lived = Lived(copying: turn)
        LockRun(lived.phone, in: lived.calendar, asked: lived.now - wait)
          .wake(.app, command, id: UUID(), at: lived.now)
        guard known.insert(Self.left(lived)).inserted else { continue }
        lives += 1
        if let what = Self.lives(lived) {
          let key = String(what.prefix { !$0.isNumber })
          wrong[key] = (
            (wrong[key]?.0 ?? 0) + 1, wrong[key]?.1 ?? "\(command) after \(wait) s: \(what)"
          )
        }
      }
    }
    #expect(wrong.isEmpty, "\(lives) lives: \(wrong)")
    #expect(lives > 0)
  }
}
