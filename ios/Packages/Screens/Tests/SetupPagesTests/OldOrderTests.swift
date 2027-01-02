import Foundation
import Pages
import Promises
import Testing

@testable import SetupPages

/// The app updates while someone is in the middle of setup, which used to ask in another order. Their
/// file is as that version wrote it.
@Suite struct OldOrderTests {
  private static let week = #""week":{"asleep":{"minutes":1410},"awake":{"minutes":420}}"#

  private func phone(_ page: String, _ more: String = "") async throws -> Phone {
    let phone = await Phone()
    let file = #"{"page":"\#(page)"\#(more)}"#
    phone.own[.setup] = try JSONDecoder().decode(SetupKept.self, from: Data(file.utf8))
    phone.reopen()
    return phone
  }

  @Test func fromWelcome() async throws {
    let phone = try await phone("setup")
    #expect(Setup.unfinished(phone.snapshot) == [.setup])
  }

  /// Times came first then. Nothing that's a step now is done.
  @Test func fromTheTimes() async throws {
    let phone = try await phone("setup-sleep", "," + Self.week)
    #expect(Setup.unfinished(phone.snapshot) == [.setup, .keepsUp])
    await phone.tap("answered")
    #expect(phone.page == .whichApps && phone.state.kept.week?.asleep == TimeOfDay(23, 30))
  }

  @Test func fromWhatKeepsThemUp() async throws {
    let phone = try await phone("setup-keeps-up", #","keepsUp":["losesTrack"],"# + Self.week)
    #expect(Setup.unfinished(phone.snapshot) == [.setup, .keepsUp])
    #expect(phone.state.kept.keepsUp == [.losesTrack] && phone.state.kept.week != nil)
  }

  @Test(arguments: ["setup-apps", "setup-plan"])
  func fromTheAppsAndThePlan(_ page: String) async throws {
    let answers = #","answered":true,"sawApps":true,"keepsUp":["losesTrack"],"# + Self.week
    let phone = try await phone(page, answers)
    let upTo: [PageID] = [.setup, .keepsUp, .typeTimes, .whichApps]
    #expect(
      Setup.unfinished(phone.snapshot) == upTo
        + (page == "setup-plan" ? [.offers, .firstPlan] : []))
    #expect(phone.state.kept.answered && phone.state.kept.week?.awake == TimeOfDay(7))
    #expect(phone.state.kept.keepsUp == [.losesTrack])
  }

  /// A window was the first step then, and nothing had been asked yet.
  @Test func fromTheWindow() async throws {
    let phone = try await phone("setup-window")
    #expect(Setup.unfinished(phone.snapshot) == [.setup, .keepsUp])
    await phone.tap("answered")
    #expect(phone.page == .askTimes)
  }

  /// They never saw the offers, so the reminder is asked for when they start, as it was.
  @Test func fromThePlanTheReminderIsStillAskedFor() async throws {
    let answers = #","answered":true,"sawApps":true,"keepsUp":["losesTrack"],"# + Self.week
    let phone = try await phone("setup-apps", answers)
    await phone.carryOut(.plan(.told(question: "keepsUp", answers: ["losesTrack"])))
    await phone.tap("choose")
    phone.page = .firstPlan
    #expect(!phone.asked.contains(.notifications))
    await phone.tap("start")
    #expect(phone.asked.last == .notifications && phone.page == .tonight)
  }

  /// Their nights filled the times in, so they're still shown as found and never become typed.
  @Test func timesFromTheirNightsStayTheirNights() async throws {
    let phone = try await phone("setup-apps", #","answered":true"#)
    phone.sleeps(.init(23, 40), .init(7))
    #expect(
      Setup.unfinished(phone.snapshot) == [
        .setup, .keepsUp, .foundTimes, .whichApps,
      ])
  }

  /// Closed while "Start" was being written down: the lock has it, the file doesn't yet. The next
  /// opening finishes setup as "Start" would have, so the second evening still comes.
  @Test func closedAsSetupEndsItIsFinishedWhole() async {
    let phone = await StartTests.atThePlan(typed: true, 19)
    let unwritten = phone.own[.setup]
    await phone.tap("start")
    phone.own[.setup] = unwritten
    #expect(Setup.hasLock(phone.snapshot) && phone.own[.setup]?.finished == false)
    await phone.carryOut(Setup.owed(phone.snapshot))
    #expect(phone.own[.setup]?.finished == true)
    #expect(phone.own[.setup]?.firstEvening == Setup.firstEvening(phone.snapshot))
  }
}
