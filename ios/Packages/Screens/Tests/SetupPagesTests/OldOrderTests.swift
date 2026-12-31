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
    #expect(Setup.unfinished(phone.snapshot) == [.setup, .firstWindow])
    await phone.tap("hang")
    await phone.tap("answered")
    #expect(phone.page == .whichApps && phone.state.kept.week?.asleep == TimeOfDay(23, 30))
  }

  @Test func fromWhatKeepsThemUp() async throws {
    let phone = try await phone("setup-keeps-up", #","keepsUp":["losesTrack"],"# + Self.week)
    #expect(Setup.unfinished(phone.snapshot) == [.setup, .firstWindow, .keepsUp])
    #expect(phone.state.kept.keepsUp == [.losesTrack] && phone.state.kept.week != nil)
  }

  @Test(arguments: ["setup-apps", "setup-plan"])
  func fromTheAppsAndThePlan(_ page: String) async throws {
    let answers = #","answered":true,"sawApps":true,"keepsUp":["losesTrack"],"# + Self.week
    let phone = try await phone(page, answers)
    let upTo: [PageID] = [.setup, .firstWindow, .keepsUp, .typeTimes, .whichApps]
    #expect(
      Setup.unfinished(phone.snapshot) == upTo + (page == "setup-plan" ? [.firstPlan] : []))
    #expect(phone.state.kept.answered && phone.state.kept.week?.awake == TimeOfDay(7))
    #expect(phone.state.kept.keepsUp == [.losesTrack])
  }

  /// Their nights filled the times in, so they're still shown as found and never become typed.
  @Test func timesFromTheirNightsStayTheirNights() async throws {
    let phone = try await phone("setup-apps", #","answered":true"#)
    phone.sleeps(.init(23, 40), .init(7))
    #expect(
      Setup.unfinished(phone.snapshot) == [
        .setup, .firstWindow, .keepsUp, .foundTimes, .whichApps,
      ])
  }

  /// Closed while "Start" was being written down: the lock has it, the file doesn't yet. The next
  /// opening finishes setup as "Start" would have, so the second evening still comes.
  @Test func closedAsSetupEndsItIsFinishedWhole() async throws {
    let phone = try await phone("setup-plan", #","answered":true,"# + Self.week)
    // As "Start" leaves the lock: apps chosen, and times of its own.
    await phone.carryOut(.lock(.choose(AppChoice(data: nil, count: 6))))
    await phone.carryOut(
      .lock(.setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(7))))))
    #expect(Setup.hasLock(phone.snapshot) && phone.own[.setup]?.finished == false)
    await phone.carryOut(Setup.owed(phone.snapshot))
    #expect(phone.own[.setup]?.finished == true)
    #expect(phone.own[.setup]?.firstEvening == Setup.firstEvening(phone.snapshot))
  }
}
