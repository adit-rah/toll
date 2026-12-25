import Foundation
import Promises
import Testing

@testable import LockRules

/// Any two commands, in either order, around every time that matters.
struct OrderTests {
  static let friend = UUID()
  static let names = [
    "now", "undo", "later", "turnIn", "planned", "skip", "usual", "urgent", "five", "keep", "again",
    "imUp", "pause", "resume", "times", "rules", "endEarly", "daytime",
  ]

  static func ask(_ name: String, _ lived: Lived) throws -> LockAsk {
    let lock = try lived.date(7, 23, 10)
    switch name {
    case "now": return .command(.lockNow(from: .widget))
    case "undo": return .command(.undo)
    case "later": return .command(.lockLater(lock + 1800))
    case "turnIn": return .command(.turnIn(lock - 120, with: friend))
    case "planned":
      return .command(.tonight(Span(lock: lock + 300, unlock: try lived.date(8, 6, 30))))
    case "skip": return .command(.skipTonight)
    case "usual": return .command(.useUsualTonight)
    case "urgent": return .command(.unlock(.urgent))
    case "five": return .command(.unlock(.fiveMinutes))
    case "keep": return .command(.keepLocked)
    case "again": return .command(.lockAgain)
    case "imUp": return .command(.imUp)
    case "pause": return .command(.pause(.chosen, until: try lived.date(10, 12)))
    case "resume": return .command(.resume)
    case "times":
      return .command(.setUsual(UsualHours(every: .init(lock: .init(22, 50), unlock: .init(6)))))
    case "rules": return .command(.setRules(NightRules(unlocksAWeek: 1)))
    case "endEarly": return .endEarlyLock
    default:
      return .command(
        .saveDaytime(
          DaytimeLock(
            id: friend, name: "", weekdays: Set(1...7), from: .init(6, 30), to: .init(8, 30))))
    }
  }

  static let moments = [(7, 23, 5), (7, 23, 10), (7, 23, 15), (8, 6, 55), (8, 7, 0), (8, 7, 5)]

  /// How it stood just before each moment, on a phone that was used until then and on one that wasn't.
  static func starts(_ moments: [(Int, Int, Int)], used: [Bool]) throws -> [(Lived, String)] {
    try moments.flatMap { day, hour, minute in
      try used.map { used in
        let lived = try Lived.setUp()
        lived.phone.readsFromDisk = 100
        let at = try lived.date(day, hour, minute)
        if used {
          // Only the last minutes: the hours before them change nothing.
          lived.skip(to: try lived.date(7, 23, 4))
          let locked = try lived.date(7, 23, 11)
          lived.use(to: min(locked, at))
        }
        lived.skip(to: at)
        return (lived, "at \(hour):\(minute), used \(used)")
      }
    }
  }

  /// The answer is the same from any program, and however many times one only looked.
  @Test(arguments: names)
  func theSameWhoeverRunsIt(first: String) throws {
    let starts = try Self.starts(Self.moments, used: [true, false])
    for second in Self.names {
      for (start, when) in starts {
        var ends: [String] = []
        for looks in [false, true] {
          let lived = Lived(copying: start)
          var story = "\(first), \(second) \(when)"
          for name in [first, second] {
            if looks { lived.ask(nil, .place) }
            let answer = lived.ask(try Self.ask(name, lived), looks ? .tap : .app)
            story += " \(answer?.refusal.map { "\($0)" } ?? "done")"
            if let wrong = lived.broken() { Issue.record("\(wrong): \(story)") }
            if looks { lived.ask(nil, .app) }
            lived.now += 2
          }
          let status = lived.status
          ends.append("\(story): \(status.state) \(String(describing: status.span))")
          for _ in 0..<8 {
            lived.use(to: lived.now + 120)
            if let wrong = lived.broken() { Issue.record("\(wrong) later: \(story)") }
          }
        }
        #expect(ends[0] == ends[1])
      }
    }
  }

  /// The program is stopped after any step of any command. The next look lands where the command
  /// would have, or where nothing had been asked.
  @Test(arguments: names)
  func stoppedBetweenAnyTwoSteps(name: String) throws {
    let moments = Self.moments + [(8, 1, 0), (7, 18, 0)]
    for (start, when) in try Self.starts(moments, used: [true]) {
      func live(_ steps: Int?, asks: Bool = true) throws -> (Lived, Bool) {
        let lived = Lived(copying: start)
        lived.phone.steps = steps
        if asks { lived.ask(try Self.ask(name, lived)) }
        let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
        lived.phone.steps = nil
        return (lived, wasStopped)
      }
      func states(_ lived: Lived) -> [Bool] {
        (0..<20).map { _ in
          lived.use(to: lived.now + 60)
          if let wrong = lived.broken() { Issue.record("\(wrong): \(name) \(when)") }
          return lived.isShut
        }
      }
      let done = states(try live(nil).0)
      let never = states(try live(nil, asks: false).0)
      for steps in 0..<60 {
        let (lived, wasStopped) = try live(steps)
        guard wasStopped else { break }
        lived.ask(nil)
        let after = states(lived)
        #expect(after == done || after == never, "\(name) \(when), \(steps) steps")
      }
    }
  }
}
