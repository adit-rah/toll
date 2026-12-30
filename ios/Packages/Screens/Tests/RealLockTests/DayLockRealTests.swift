import Foundation
import Pages
import Promises
import Testing

@testable import LockRules
@testable import LockSettingsPages

/// The daytime locks' buttons against the real lock: none that's shown is refused.
@Suite struct RealDayLockTests {
  let study = UUID()

  private func lived(from: TimeOfDay, to: TimeOfDay) throws -> Lived {
    let lived = try Lived.setUp()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: study, name: "Study", weekdays: Set(1...7), from: from, to: to)))
    return lived
  }

  private func edit(_ lived: Lived) -> (LockSettings.State, Page) {
    var state = LockSettings.State()
    let row = PageInput.tap("daytime-\(study.uuidString)")
    _ = LockSettings.tap(row, on: .lockedApps, &state, lived.shown)
    return (state, LockSettings.page(.daytimeLock, state, lived.shown))
  }

  @Test(arguments: [6, 8, 9, 10, 16, 18, 23], ["save-day", "skip-day", "delete"])
  func aButtonThatIsShownIsTaken(hour: Int, button: String) throws {
    let lived = try lived(from: .init(9), to: .init(17))
    lived.use(to: try lived.date(8, hour, 5))
    var (state, page) = edit(lived)
    let shown =
      page.main.map { [$0] } ?? []
    let inParts = page.parts.compactMap { if case .button(let one) = $0 { one } else { nil } }
    guard (shown + page.others + inParts).contains(where: { $0.id == button && $0.enabled })
    else { return }
    for case .send(.lock(let command)) in LockSettings.tap(
      .tap(button), on: .daytimeLock, &state, lived.shown)
    {
      #expect(lived.send(command)?.refusal == nil)
    }
  }

  @Test func takingASkipBackSaysWhetherItLocksAtOnce() throws {
    let lived = try lived(from: .init(15), to: .init(16))
    lived.use(to: try lived.date(7, 14, 30))
    lived.send(.skipDaytimeToday(study))
    #expect(edit(lived).1.others.map(\.label.text) == ["Don’t skip today"])
    lived.use(to: try lived.date(7, 15, 30))
    #expect(edit(lived).1.others.map(\.label.text) == ["Don’t skip, and lock now"])
  }

  @Test func aDeletedLockComesBack() throws {
    let lived = try lived(from: .init(9), to: .init(17))
    var (state, _) = edit(lived)
    for case .send(.lock(let command)) in LockSettings.tap(
      .tap("delete"), on: .daytimeLock, &state, lived.shown)
    {
      lived.send(command)
    }
    #expect(lived.book.daytime.isEmpty)
    for case .send(.lock(let command)) in LockSettings.tap(
      .tap("undo-delete"), on: .lockedApps, &state, lived.shown)
    {
      lived.send(command)
    }
    #expect(lived.book.daytime.map(\.id) == [study])
  }
}
