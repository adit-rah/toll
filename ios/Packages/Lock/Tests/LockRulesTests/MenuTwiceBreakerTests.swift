import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// "It's urgent" on a locked app, on a phone so slow that the lock needs more than a second. Then the menu opens
/// apps without it, beside the lock itself: once, twice, or while the app does the same. They're out for 5
/// minutes from the last tap, it counts as often as they tapped at most, and after that all is as on a fast
/// phone.
@Suite(.serialized) struct MenuTwiceBreakerTests {
  private struct Phone {
    let phone: CountedPhone
    let turn = OneAtATime()
    let monitor: LockHere
    let now: Date
    init() async throws {
      let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
      self.phone = phone
      monitor = SlowProgram(phone).here(isApp: false) { [turn] in turn.alone($0) }
      now = phone.goes(to: day + 9 * 3600 + 2400)
      await monitor.ask(nil, .place, at: now)
      #expect(phone.within { !$0.shields.isEmpty })
    }
    var isShut: Bool { phone.within { !$0.shields.isEmpty } }
    /// Each call to Screen Time takes this program as long.
    func slow(_ seconds: TimeInterval, isApp: Bool) -> LockHere {
      let program = SlowProgram(phone)
      program.before.now = { call in
        switch call {
        case .look, .put: break
        default: Thread.sleep(forTimeInterval: seconds)
        }
      }
      return program.here(isApp: isApp) { [turn] in turn.alone($0) }
    }
    /// How many looks iPhone's calls made.
    func use(for minutes: Int, _ each: (Int) -> Void = { _ in }) async -> Int {
      var looks = 0
      for minute in 1...minutes {
        let now = phone.goes(to: phone.within { $0.now } + 60)
        for call in phone.within({ $0.calls(at: now) }) {
          looks += 1
          await monitor.ask(nil, call, at: now)
        }
        each(minute)
      }
      return looks
    }
  }

  enum Who: Sendable, CaseIterable { case menu, menuTwice, menuTwiceAtOnce, menuAndApp }

  @Test(arguments: Who.allCases, [0.02, 0.06]) func theyAreOutForFiveMinutes(
    _ who: Who, each: TimeInterval
  ) async throws {
    let all = try await Phone()
    let phone = all.phone
    let second = who == .menuTwice ? all.now + 4 : all.now
    let one = all.slow(each, isApp: false)
    let first = Task {
      await onAThread { one.answer(.tap, .unlock(.urgent), heard: one.tap(at: all.now)).0 }
    }
    var other: Task<LockAnswer?, Never>?
    if who != .menu {
      if who == .menuTwice {
        try await Task.sleep(for: .seconds(0.7))
        phone.goes(to: second)
      }
      let two = all.slow(each, isApp: who == .menuAndApp)
      other = Task {
        let answer = Task {
          await two.ask(.unlock(.urgent), who == .menuAndApp ? .app : .tap, at: second)
        }
        guard who == .menuAndApp else { return await answer.value }
        try? await Task.sleep(for: .seconds(1))
        await onAThread {
          _ = BareWayOut(phone, disk: { phone }).open(at: second, in: .current)
        }
        return await answer.value
      }
    }
    _ = await first.value
    _ = await other?.value
    // Whatever goes on behind the answer.
    try await Task.sleep(for: .seconds(6))
    #expect(!all.isShut, "locked after the tap")
    var shut: [Int] = []
    var states: [Bool] = []
    _ = await all.use(for: 8) { minute in
      states.append(all.isShut)
      if all.isShut { shut.append(minute) }
    }
    #expect(shut.first ?? 99 >= 5 && shut.first ?? 99 <= 7 && shut.count >= 2, "locked at \(shut)")
    let uses = all.monitor.book.note?.urgent ?? 0
    #expect(uses >= 1 && uses <= (who == .menu ? 1 : 2), "counted \(uses) times")
    // Till the morning, with nothing else asked.
    let looks = await all.use(for: 5 * 60)
    let left = phone.within { $0.files[LockFiles.looking] }.map {
      String(decoding: $0, as: UTF8.self)
    }
    print(
      "MENU \(who) \(each): uses \(uses), shut \(shut), \(looks) looks in 5 hours, \(left ?? "no mark")"
    )
    #expect(looks < 4, "\(looks) looks in the 5 hours after, \(left ?? "")")
    #expect(all.isShut)
  }
}
