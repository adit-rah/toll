import Foundation
import Promises
import StandIns
import Testing

@testable import LockDevice
@testable import LockRules

/// The promises around a refused timer, lived in random orders and cut off at every step.
struct RefusedTimersBreakerTests {
  /// How a timer that locks apps again is made: usual or longer, its end, or hours with no date.
  private static func shape(_ timer: LockTimer, by now: Date) -> Int {
    guard case .once(let span) = timer.hours else { return 3 }
    if span.seconds >= 14 * 3600 { return 1 }
    return span.lock < now ? 2 : 0
  }
  private static func locksAgain(_ name: String) -> Bool {
    name.hasPrefix("relock.") || name.hasPrefix("wayout.")
  }

  private func locked(onIPhone: Bool) throws -> Lived {
    let lived = Lived(onIPhone: onIPhone)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(8, 1) + 17)
    #expect(lived.isShut)
    return lived
  }

  /// Open with no reason: the night is on, no unlock holds them open, and they aren't shut.
  private func wrong(_ lived: Lived) throws -> String? {
    let book = lived.book
    // Hours with no date begin with the next whole minute, so up to 59 seconds pass as "due".
    let late = book.unlock.map { lived.now.timeIntervalSince($0.locksAgain) }
    if let broken = lived.broken(),
      !(broken.hasPrefix("due") && late.map { $0 >= 0 && $0 < 60 } == true)
    {
      return broken
    }
    let morning = try lived.date(8, 7, 1)
    if lived.now >= morning, lived.now < (try lived.date(8, 23, 9)), lived.isShut {
      return "shut past the unlock time"
    }
    guard let on = book.night, on.span.unlock > lived.now + 60, !lived.isShut else { return nil }
    guard let unlock = book.unlock else { return "open with no unlock" }
    if !unlock.hasNoTimer, lived.now >= unlock.locksAgain + 90 { return "not locked again" }
    return nil
  }

  @Test(arguments: [false, true]) func randomLives(onIPhone: Bool) throws {
    let commands: [LockCommand] = [
      .unlock(.urgent), .unlock(.urgent), .unlock(.fiveMinutes), .unlock(.fiveMinutes),
      .unlockForHelp, .lockAgain, .keepLocked, .imUp,
    ]
    var failed: [String] = []
    for seed in 0..<(onIPhone ? 150 : 1200) {
      var dice = Dice(seed: UInt64(seed))
      func roll(_ below: Int) -> Int { Int(dice.next() % UInt64(below)) }
      let lived = try locked(onIPhone: onIPhone)
      var log: [String] = []
      for _ in 0..<14 {
        let what = roll(10)
        if what < 3 {
          let taken = roll(32)
          let now = lived.now
          let needsRoom = taken & 16 != 0
          lived.phone.refuses = { [unowned phone = lived.phone] in
            guard Self.locksAgain($0.name) else { return false }
            if needsRoom, phone.timers[LockBook.middayName] != nil { return true }
            return taken & (1 << Self.shape($0, by: now)) != 0
          }
          log.append("refuse \(taken)")
        } else if what < 6 {
          let command = commands[roll(commands.count)]
          let answer = lived.send(command, .tap)
          log.append("\(command) \(String(describing: answer?.refusal))")
          if command == .unlock(.urgent), answer?.refusal == nil, lived.isShut {
            failed.append("\(seed): urgent left apps shut: \(log)")
          }
          lived.hear()
        } else if what < 9 {
          let by = TimeInterval([5, 45, 90, 200, 330, 700, 4000][roll(7)])
          lived.use(to: lived.now + by)
          log.append("use \(by)")
        } else {
          lived.now += TimeInterval([30, 600, 5000, 30000][roll(4)])
          lived.hear()
          log.append("unused, now \(lived.now)")
        }
        if let why = try wrong(lived) {
          failed.append("\(seed): \(why): \(log.suffix(6))")
          break
        }
      }
      // Left alone and then in use all morning: nothing stays shut.
      lived.use(to: try lived.date(8, 7, 2))
      if lived.now < (try lived.date(8, 23)), lived.isShut {
        failed.append("\(seed): held: \(log)")
      }
      if failed.count > 3 { break }
    }
    #expect(failed.isEmpty, "\(failed.joined(separator: "\n"))")
  }

  /// The program is stopped after each step in turn, and the phone goes on being used.
  @Test(arguments: [UnlockKind.urgent, .fiveMinutes], [0, 1, 2, 3, 4])
  func cutOffAtEveryStep(kind: UnlockKind, way: Int) throws {
    for steps in 0..<40 {
      let lived = try locked(onIPhone: false)
      let now = lived.now
      lived.phone.refuses = { [unowned phone = lived.phone] in
        guard Self.locksAgain($0.name) else { return false }
        // 4: room has to be made.
        if way == 4 { return phone.timers[LockBook.middayName] != nil }
        return Self.shape($0, by: now) < way
      }
      lived.phone.steps = steps
      lived.send(.unlock(kind), .tap)
      lived.phone.steps = nil
      lived.phone.refuses = { _ in false }
      lived.hear()
      lived.use(to: now + 480)
      #expect(lived.isShut, "cut off after \(steps) steps")
      #expect(lived.broken() == nil)
      lived.use(to: try lived.date(8, 7, 2))
      #expect(!lived.isShut, "held after \(steps) steps")
    }
  }

  /// "It's urgent" from a locked app, whatever iPhone and the files do.
  @Test(arguments: [0, 1, 2, 3, 4, 5]) func urgentAlwaysOpens(trouble: Int) throws {
    for onIPhone in [false, true] {
      let lived = try locked(onIPhone: onIPhone)
      lived.phone.refuses = { _ in true }
      switch trouble {
      case 1: lived.phone.saved = .unreadable
      case 2: lived.phone.saved = .nowhere
      case 3: lived.phone.data = Data("{".utf8)
      case 4: lived.phone.canWrite = false
      case 5: lived.phone.saved = .newer
      default: break
      }
      let answer = lived.send(.unlock(.urgent), .tap)
      #expect(!lived.isShut, "\(trouble) \(onIPhone)")
      #expect(answer?.refusal == nil, "\(trouble) \(String(describing: answer?.refusal))")
    }
  }

  /// The one before is still open when it's urgent again, and then iPhone takes nothing.
  @Test(arguments: [30, 90, 180, 290]) func twoUnlocksOverlap(after: Int) throws {
    for first in [UnlockKind.urgent, .fiveMinutes] {
      let lived = try locked(onIPhone: false)
      lived.send(.unlock(first), .tap)
      lived.use(to: lived.now + TimeInterval(after))
      lived.phone.refuses = { _ in true }
      #expect(lived.send(.unlock(.urgent), .tap)?.refusal == nil)
      #expect(!lived.isShut && lived.broken() == nil)
      let again = try #require(lived.book.unlock?.locksAgain)
      lived.phone.refuses = { _ in false }
      lived.use(to: again + 61)
      #expect(lived.isShut, "\(first) \(after)")
    }
  }

  /// Around midnight and the night the clocks go forward, with only the hours with no date taken.
  @Test(arguments: [(3, 7, 23, 56), (3, 13, 1, 57), (10, 31, 23, 58), (11, 1, 0, 57)], [1, 2, 3])
  func aroundMidnightAndAClockChange(at: (Int, Int, Int, Int), way: Int) throws {
    let lived = Lived(onIPhone: false)
    lived.now = try lived.date(at.1, 14, month: at.0, year: 2027)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    var tap = try lived.date(at.1, at.2, at.3, month: at.0, year: 2027, second: 17)
    if tap < lived.now { tap += 86_400 }
    lived.use(to: tap)
    #expect(lived.isShut)
    lived.phone.refuses = { Self.locksAgain($0.name) && Self.shape($0, by: tap) < way }
    lived.send(.unlock(.urgent), .tap)
    lived.hear()
    #expect(!lived.isShut && !lived.status.hasNoTimerToLock)
    lived.use(to: tap + 360)
    #expect(lived.isShut)
  }
}
