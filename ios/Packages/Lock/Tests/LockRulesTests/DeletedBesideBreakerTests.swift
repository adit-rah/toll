import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// Two looks are asleep in the middle of a call as somebody deletes everything. They wake much later, before or
/// after the lock is set up anew. Nothing they do locks anybody for long or takes away what was set up since,
/// and in the end no timer is left.
struct DeletedBesideBreakerTests {
  typealias Two = TwoAtOnceBreakerTests
  typealias Three = ThreeAtOnceBreakerTests
  static let every =
    ProcessInfo.processInfo.environment["EVERY"].flatMap { Int($0) } ?? 5

  /// Apps are about to be shut, or are.
  private static func night(_ part: Int) throws -> (Lived, MadeUpIPhone) {
    let base = try Two.lived([.relocking, .locking, .night][part % 3])
    base.phone.ticks = Ticks(boot: "0", seconds: 1e6)
    if part % 3 == 2 { base.ask(nil) }
    return (base, try #require(base.phone as? MadeUpIPhone))
  }
  private static func copy(_ base: Lived) throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(copying: base)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    phone.now = lived.now
    return (lived, phone)
  }
  private static func whole(_ phone: MadeUpIPhone, _ command: LockCommand?) {
    Three.start(.init(.app, command), on: phone, isApp: true).goOn()
  }
  /// Minutes in a row that apps were locked, at most.
  private static func use(_ lived: Lived, _ phone: MadeUpIPhone, _ minutes: Int) -> Int {
    var (row, most) = (0, 0)
    for _ in 0..<minutes {
      Three.pass(lived, phone, 60)
      Three.hear(lived, phone)
      row = lived.isShut ? row + 1 : 0
      most = max(most, row)
    }
    return most
  }

  /// The deletion ends after `ends` calls. One look makes one more call when it wakes and is ended there, the
  /// other goes on to its end.
  @Test(arguments: 0..<6) func endedAtEachCall(_ part: Int) throws {
    let (base, _) = try Self.night(part)
    var (wrong, tried, looks): ([String], Int, Int) = ([], 0, 0)
    for asleep in stride(from: part, to: 48, by: 6) {
      for ends in stride(from: asleep % Self.every, to: 160, by: Self.every) {
        let (lived, phone) = try Self.copy(base)
        let one = Three.start(.init(.tap), on: phone, isApp: false)
        one.goOn(asleep)
        let two = Three.start(.init(.place), on: phone, isApp: false)
        two.goOn((asleep + 13) % 48)
        defer {
          one.goOn()
          two.goOn()
        }
        if one.isOver && two.isOver { continue }
        Three.pass(lived, phone, 90)
        let deletion = Three.start(.init(.app, .deleteEverything), on: phone, isApp: true)
        deletion.goOn(ends)
        let isDone = deletion.isOver
        defer { deletion.goOn() }
        let isGone = phone.files[LockFiles.book] == nil
        tried += 1
        func say(_ what: String) {
          wrong.append("asleep \(asleep), ended \(ends)\(isDone ? " whole" : ""): \(what)")
        }
        if isGone {
          var most = Self.use(lived, phone, 47)
          one.goOn(1)
          most = max(most, Self.use(lived, phone, 120))
          two.goOn()
          most = max(most, Self.use(lived, phone, 150))
          if most > 21 { say("locked \(most) min, timers \(phone.timers.keys.sorted())") }
          _ = Self.use(lived, phone, 16 * 60)
          if lived.isShut { say("locked at the end") }
          // One that was ended leaves its own daily timers until the app is opened, as it always did.
          let left = phone.timers.keys.sorted()
          if isDone, !left.isEmpty { say("timers stay: \(left)") }
          if isDone, !phone.files.isEmpty { say("files stay: \(phone.files.keys.sorted())") }
        } else {
          _ = Self.use(lived, phone, 21)
          // Open is what they asked for.
          if lived.isShut, let what = lived.broken() { say("the book's still there: \(what)") }
        }
        if isDone { break }
      }
    }
    looks = tried
    #expect(wrong.isEmpty, "\(wrong.count) of \(looks): \(wrong.prefix(6))")
    #expect(tried > 0)
  }

  /// `third` is the look that the one timer brings, asleep after as many calls. Everything is set up anew then,
  /// and only after that do all of them go on.
  @Test(arguments: 0..<6) func setUpAnewRightAfter(_ part: Int) throws {
    let (base, _) = try Self.night(part)
    var (wrong, tried, gone): ([String], Int, Set<Int>) = ([], 0, [])
    for asleep in stride(from: part, to: 48, by: 6) {
      for third in stride(from: asleep % Self.every, to: 160, by: Self.every) {
        for shuts in [false, true] {
          let (lived, phone) = try Self.copy(base)
          let one = Three.start(.init(.tap), on: phone, isApp: false)
          one.goOn(asleep)
          let two = Three.start(.init(.place), on: phone, isApp: false)
          two.goOn((asleep + 13) % 48)
          if one.isOver && two.isOver {
            one.goOn()
            two.goOn()
            continue
          }
          Three.pass(lived, phone, 90)
          Self.whole(phone, .deleteEverything)
          Three.pass(lived, phone, 330)
          // What one of them shuts as it wakes.
          if shuts { phone.shields["lock"] = AppChoice(data: Data([1]), count: 6) }
          let look = Three.start(
            .init(.timer("retry.x", isStart: true)), on: phone, isApp: false)
          look.goOn(third)
          let isOver = look.isOver
          Three.pass(lived, phone, 40)
          let calendar = lived.calendar
          _ = LookTurn.take(
            nil, .app, alone: { $0() },
            {
              var known = PhoneLock.Known()
              (known.access, known.phone, known.ticks) = (.allowed, "this phone", phone.ticks)
              return PhoneLock(phone, phone, in: calendar, known, clock: { phone.now })
            }, now: { _ in phone.now },
            { lock, now, _, _ in
              LockRun(lock, in: calendar)
                .begin(with: LockStart(usual: nil, apps: AppChoice()), id: UUID(), at: now)
            })
          Self.whole(phone, .choose(AppChoice(data: Data([2]), count: 2)))
          let hours = UsualHours(every: .init(lock: .init(22), unlock: .init(6)))
          Self.whole(phone, .setUsual(hours))
          let before = lived.book
          tried += 1
          func say(_ what: String) {
            wrong.append("asleep \(asleep), third \(third)\(shuts ? " shut" : ""): \(what)")
          }
          if before.usual != hours { say("not set up: \(before.usual as Any)") }
          for lane in [look, one, two] {
            Three.pass(lived, phone, 20)
            lane.goOn()
          }
          if before.usual == hours, lived.book.usual != hours {
            gone.insert(third)
            say("what was set up is gone")
          }
          _ = Self.use(lived, phone, 21)
          if let what = lived.broken() { say(what) }
          // The next night, on its own.
          while lived.now < (try lived.date(8, 22, 1)) {
            Three.pass(lived, phone, 600)
            Three.hear(lived, phone)
          }
          if lived.book.usual == hours, !lived.isShut { say("the next night isn't locked") }
          if isOver { break }
        }
      }
    }
    #expect(
      wrong.isEmpty, "\(wrong.count) of \(tried), after \(gone.sorted()) calls: \(wrong.prefix(6))")
    #expect(tried > 0)
  }
}
