import Foundation
import Pages
import Promises
import Testing

@testable import SetupPages

/// Setup left half-way in the version before, at each page it could be left at and with each kind of
/// answer. From there it goes on to the plan, also when the app is closed on each page of the way.
@Suite struct OldFileWalkTests {
  private static let pages = [
    "setup", "setup-sleep", "setup-keeps-up", "setup-apps", "setup-plan",
  ]
  private static let week = #""week":{"asleep":{"minutes":1410},"awake":{"minutes":420}}"#
  private static let answers = [
    "", week,
    week + #","weekend":{"asleep":{"minutes":30},"awake":{"minutes":540}},"sentWeekend":true"#,
    #""answered":true,"keepsUp":["troubleSleeping"]"#,
    #""answered":true,"keepsUp":["scheduleChanges"],"sleepsInDay":true"#,
    #""answered":true,"keepsUp":["cantStopThinking"],"bed":{"minutes":1380},"# + week,
    #""justTheLock":true,"answered":true"#,
    #""answered":true,"sawApps":true,"holds":true,"choosesApps":true,"# + week,
  ]

  @Test(arguments: pages, answers) func itGoesOnToThePlan(from page: String, answers: String)
    async throws
  {
    for closing in [false, true] { try await walk(from: page, answers, closing: closing) }
  }

  private func walk(from page: String, _ answers: String, closing: Bool) async throws {
    let phone = await Phone()
    let more = answers.isEmpty ? "" : "," + answers
    phone.own[.setup] = try JSONDecoder().decode(
      SetupKept.self, from: Data(#"{"page":"\#(page)"\#(more)}"#.utf8))
    phone.reopen()
    var way: [PageID] = [phone.page]
    var closedOn: Set<PageID> = []
    for _ in 0..<24 where phone.page != .firstPlan {
      await goOn(phone)
      way.append(phone.page)
      // Closed once on each page they come to, before they touch it. Some lead back a page or two.
      if closing, closedOn.insert(phone.page).inserted {
        let before = phone.own[.setup]
        phone.reopen()
        #expect(phone.own[.setup] == before)
      }
    }
    let said = way.map(\.rawValue).joined(separator: " ")
    #expect(phone.page == .firstPlan, "\(said)")
    #expect(phone.drawn.main?.enabled == true, "\(said)")
  }

  private func goOn(_ phone: Phone) async {
    switch phone.page {
    case .keepsUp: await phone.tap("answered")
    case .howOften: await phone.tap("often-less")
    case .daySleep: await phone.tap("day-yes")
    case .whichApps: await phone.chooseApps()
    default: if let main = phone.drawn.main { await phone.tap(main.id) }
    }
  }
}
