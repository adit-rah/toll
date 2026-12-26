import Foundation
import Promises
import StandIns
import Testing
import Words

@testable import LockRules
@testable import SettingsPages

/// Pause, ill and away: does each sentence say what the real lock then does?
@Suite struct PauseBreakerTests {
  enum Before: CaseIterable { case nothing, skipped, gotUp, lockedEarly, daytimeLock }

  static let moments: [(Int, Int)] = [
    (0, 30), (5, 30), (6, 50), (8, 10), (11, 30), (12, 30), (15, 30), (18, 20), (22, 40), (23, 30),
  ]

  /// Tuesday the 8th, with one thing already done.
  private func lived(_ before: Before, _ hour: Int, _ minute: Int) throws -> Lived? {
    let lived = try Lived.setUp()
    let then = try lived.date(8, hour, minute)
    switch before {
    case .nothing: break
    case .skipped:
      lived.use(to: then - 7200)
      guard !lived.isShut else { return nil }
      lived.send(.skipTonight)
    case .gotUp:
      guard hour == 5 || hour == 6 else { return nil }
      lived.use(to: then - 600)
      lived.send(.imUp)
    case .lockedEarly:
      guard hour == 22 || hour == 18 else { return nil }
      lived.use(to: then - 600)
      lived.send(.lockNow(from: .app))
    case .daytimeLock:
      lived.send(
        .saveDaytime(
          DaytimeLock(
            id: UUID(), name: "Study", weekdays: Set(1...7), from: .init(15), to: .init(16))))
    }
    lived.use(to: then)
    return lived
  }

  /// "Your apps won't lock", or "stay locked until" a time and won't after it.
  @Test(arguments: Before.allCases, ["tonight", "week", "open"])
  func aPauseKeepsItsWord(_ before: Before, _ choice: String) throws {
    for (hour, minute) in Self.moments {
      guard let lived = try lived(before, hour, minute) else { continue }
      let page = lived.change(.pause)
      guard page.choices.contains(where: { $0.id == choice }) else { continue }
      let about = "\(before) \(hour):\(minute) \(choice): \(page.lead?.text.plain ?? "")"
      let staysUntil = page.lead?.text.contains("stay locked") == true ? lived.status.span : nil
      let refusal = lived.tap(.choose("pause", choice), on: .pause)
      #expect(refusal == nil, "\(about)")
      if let staysUntil {
        #expect(lived.isShut, "\(about)")
        lived.use(to: staysUntil.unlock + 60)
      }
      let end: Date
      if choice == "tonight" {
        // Until the night that's ahead, or going on, is over.
        end = try lived.date(hour < 7 ? 8 : 9, 7)
      } else {
        let now = lived.change(.pause)
        #expect(now.main?.id == "on" && now.others.isEmpty, "\(about): \(now.all)")
        end = try lived.date(choice == "week" ? 14 : 18, 12)
      }
      let shut = lived.firstShut(before: end)
      if choice == "tonight", before == .daytimeLock, hour < 16 {
        // Only the night is skipped, and the choice says what isn't.
        let detail = page.choices.first { $0.id == choice }?.detail?.text
        #expect(detail == "Study still locks today", "\(about)")
        let ends = try lived.date(8, 16, 1)
        #expect(shut.map { $0 < ends } == true, "\(about)")
        lived.use(to: ends)
        #expect(lived.firstShut(before: end) == nil, "\(about)")
        continue
      }
      #expect(shut == nil, "\(about): shut at \(String(describing: shut))")
    }
  }

  /// The day a week's pause names is the day apps lock again.
  @Test(arguments: Before.allCases) func theDayItNamesIsTheDayTheyLockAgain(_ before: Before) throws
  {
    for (hour, minute) in Self.moments {
      guard let lived = try lived(before, hour, minute) else { continue }
      lived.tap(.choose("pause", "week"), on: .pause)
      let said = lived.change(.pause).lead?.text.plain ?? ""
      guard let until = lived.shown.pause?.until else {
        Issue.record("\(before) \(hour):\(minute) no pause: \(said)")
        continue
      }
      if lived.isShut, let span = lived.status.span { lived.use(to: span.unlock + 60) }
      let shut = lived.firstShut(before: until + 3 * 86_400)
      let day = shut.map { lived.calendar.isDate($0, inSameDayAs: until) }
      #expect(day == true, "\(before) \(hour):\(minute) \(said) \(String(describing: shut))")
    }
  }

  /// Turned back on inside the usual hours, apps lock at once. Home says so before the tap.
  @Test(arguments: [(PageID.pause, "on"), (.pausedOpen, "on"), (.ill, "normal")])
  func turningItBackOnAtNightSaysThatAppsLockNow(_ page: PageID, _ button: String) throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 20))
    lived.tap(.choose("pause", "open"), on: .pause)
    if page == .ill { lived.send(.pause(.ill, until: nil)) }
    lived.use(to: try lived.date(8, 1))
    var now = lived.shown
    if page == .ill { now.situation.insert(.ill) }
    let said = Changes.page(page, .init(), now).all
    var state = Changes.State()
    for case .send(.lock(let command)) in Changes.tap(.tap(button), on: page, &state, now) {
      lived.send(command)
    }
    #expect(!lived.isShut || said.contains("lock now"), "\(said)")
  }

  /// "Turn on and lock now" is there when apps then lock at once, and only then. No page is told of a
  /// night that was skipped before the pause, so there it may say so for nothing. It's never silent.
  @Test(arguments: Before.allCases, ["week", "open"])
  func lockNowIsSaidExactlyWhenItIsSo(_ before: Before, _ choice: String) throws {
    for (hour, minute) in Self.moments + [(6, 44), (6, 46), (15, 10)] {
      guard let lived = try lived(before, hour, minute) else { continue }
      lived.tap(.choose("pause", choice), on: .pause)
      // While apps are locked the pause waits, and there's nothing to turn on.
      guard lived.change(.pause).main?.id == "on" else { continue }
      let said = lived.change(.pause).buttons
      lived.tap(.tap("on"), on: .pause)
      let about = "\(before) \(hour):\(minute) \(choice): \(said)"
      let warns = said.contains("Turn on and lock now")
      if before == .skipped {
        #expect(warns || !lived.isShut, "\(about)")
      } else {
        #expect(warns == lived.isShut, "\(about)")
      }
    }
  }

  /// "Your apps still lock." on the pages for being ill and away.
  @Test(arguments: [PageID.ill, .away]) func appsStillLockWhenItSaysSo(_ page: PageID) throws {
    for before in Before.allCases {
      for (hour, minute) in Self.moments {
        guard let lived = try lived(before, hour, minute) else { continue }
        var now = lived.shown
        if page == .ill { now.situation.insert(.ill) }
        let said = Changes.page(page, .init(), now).all
        guard said.contains("Your apps still lock") else { continue }
        let shut = lived.firstShut(before: try lived.date(9, 1))
        #expect(shut != nil, "\(before) \(hour):\(minute) \(said)")
      }
    }
  }

  /// A page left open: the lock comes on, and then the choice is made. "Tonight only" is refused by
  /// then, and home says why.
  @Test(arguments: ["week", "open"])
  func aChoiceMadeAfterTheLockCameOnIsNotLost(_ choice: String) throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 23, 5))
    var state = Changes.State()
    lived.use(to: try lived.date(7, 23, 15))
    #expect(lived.isShut)
    let steps = Changes.tap(.choose("pause", choice), on: .pause, &state, lived.shown)
    var refused: LockAnswer.Refusal?
    for case .send(.lock(let command)) in steps { refused = lived.send(command)?.refusal }
    #expect(refused == nil && lived.isShut, "\(choice): \(String(describing: refused))")
  }
}
