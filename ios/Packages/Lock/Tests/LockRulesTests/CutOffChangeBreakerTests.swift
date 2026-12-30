import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// The program ends at any of its calls, right before the app is updated, put back to an older version, or
/// everything is deleted. Only iPhone's timers wake the lock after that.
struct CutOffChangeBreakerTests {
  typealias Life = MindedNightBreakerTests.Life
  static let moments = [(8, 1, 0), (8, 6, 59), (8, 7, 0), (8, 9, 0), (7, 23, 10)]
  static let commands: [LockCommand?] = [
    nil, .unlock(.urgent), .unlock(.fiveMinutes), .unlockForHelp, .lockAgain, .imUp,
  ]

  /// `EVERY=1` for all of the calls.
  static let every = ProcessInfo.processInfo.environment["EVERY"].flatMap { Int($0) } ?? 3

  func at(_ moment: (Int, Int, Int)) throws -> Lived {
    let lived = try Self.evening()
    lived.use(to: try lived.date(moment.0, moment.1, moment.2) - 60)
    lived.now += 60
    return lived
  }
  private static func evening() throws -> Lived {
    let lived = Lived(onIPhone: true)
    lived.ids = Dice(seed: 3)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.send(
      .saveDaytime(
        DaytimeLock(
          id: UUID(), name: "", weekdays: Set(1...7), from: .init(9), to: .init(11, 30))))
    return lived
  }

  /// The older version's look has no turn, and leaves a mark that says only what woke it.
  @Test(arguments: moments.indices, [true, false]) func anotherVersionGoesOn(
    _ index: Int, isUpdate: Bool
  ) throws {
    let base = try at(Self.moments[index])
    var wrong: [String] = []
    var most = 0
    for command in Self.commands {
      for steps in stride(from: index % Self.every, to: 90, by: Self.every) {
        let life = try Life(base)
        life.phone.steps = steps
        if isUpdate { life.lived.ask(command, .tap) } else { life.look(.tap, command) }
        let isOver = life.phone.isAlive()
        life.phone.steps = nil
        let had = life.looks.count
        // Ended right after apps were open for a call for help, and before that was written down. The timer that
        // locks them again was set before, so they have their hour, and are locked again to the minute. Version
        // 0.4.36 did the same at the same call.
        let hasItsHour =
          command == .unlockForHelp && !life.lived.isShut && life.lived.book.unlock == nil
          && life.phone.timers.keys.contains { $0.hasPrefix("relock.") }
        let limit = hasItsHour ? 60 : 21
        for minute in 1...(26 * 60) {
          if isUpdate { life.minute() } else { life.lived.use(to: life.lived.now + 60) }
          if minute >= limit, let what = life.lived.broken() {
            wrong.append("\(command as Any) \(steps): \(minute) min, \(what)")
            break
          }
        }
        most = max(most, life.looks.count - had)
        if isOver { break }
      }
    }
    print("VERSION \(index) \(isUpdate): \(wrong.count) wrong, at most \(most) looks in 26 hours")
    #expect(wrong.isEmpty, "\(wrong.prefix(8))")
  }

  /// `late` is one last call of a look that was asleep, which shuts an app after the deletion was ended.
  @Test(arguments: [0, 1, 3], [false, true]) func aDeletionThatIsEnded(_ index: Int, late: Bool)
    throws
  {
    let base = try at(Self.moments[index])
    var (shut, looks, left): ([String], Int, Set<String>) = ([], 0, [])
    for steps in 0..<120 {
      let life = try Life(base)
      if late { life.set([(life.lived.now - 600, nil)]) }
      life.phone.steps = steps
      life.look(.app, .deleteEverything)
      let isOver = life.phone.isAlive()
      life.phone.steps = nil
      let isGone = life.phone.files[LockFiles.book] == nil
      if late { life.phone.shields["lock"] = AppChoice(data: Data([1]), count: 6) }
      let had = life.looks.count
      if isGone {
        var minutes: [Int] = []
        for minute in 1...(26 * 60) {
          life.minute()
          if life.lived.isShut { minutes.append(minute) }
        }
        if minutes.count > (late ? 20 : 0) {
          shut.append(
            "\(steps): \(minutes.count) min, last \(minutes.last ?? 0), timers \(life.phone.timers.count)"
          )
        }
        looks = max(looks, life.looks.count - had)
        left.formUnion(life.phone.files.keys)
        if late {
          life.look(.tap)
          #expect(!life.lived.isShut, "a tap on the locked app doesn't open it, \(steps)")
        }
      }
      if isOver { break }
    }
    print(
      "DELETE \(index) \(late): \(shut.count) stay shut \(shut); \(looks) looks in 26 h; files \(left.sorted())"
    )
    #expect(shut.isEmpty, "\(shut.prefix(6))")
  }
}
