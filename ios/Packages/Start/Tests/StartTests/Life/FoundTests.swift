import AllPages
import Foundation
import Promises
import StageRules
import StartKeepers
import Testing

@testable import Messages

/// What living as someone turned up, each with its shortest steps.
@MainActor @Suite struct FoundTests {
  /// A new phone, set up on a Tuesday evening by someone who loses track of time.
  private func setUp() async -> Someone {
    let someone = Someone()
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    return someone
  }

  @Test func theWeeklyReviewOnHomeOpensAPage() async {
    let someone = await setUp()
    for _ in 0..<5 {
      someone.wait(till: 12)
    }
    await someone.launch()
    #expect(someone.page?.shown.contains("Your weekly review is ready") == true)
    await someone.tap("question")
    #expect(someone.pageID != .tonight, "the tap does nothing")
  }

  @Test func everyMessageOpensAPageThatIsDrawn() async {
    let someone = Someone()
    await someone.launch()
    let now = someone.host.snapshot()
    let features = AllPages.list.adding(NotBuilt.self)
    let missing = Recipe.all.map(\.opens).filter { Journey(features, at: $0, now) == nil }
    #expect(Set(missing.map(\.rawValue)) == [])
  }

  /// Setup asks to send notifications, for a reminder that's in the plan.
  @Test func theReminderSetupAskedForIsHandedToIPhone() async {
    let someone = await setUp()
    #expect(someone.trail.contains { $0.contains("ask(Promises.SystemQuestion.notifications)") })
    someone.wait(till: 12)
    await someone.launch()
    #expect(!someone.iPhone.state.withLock { $0.notifications }.isEmpty)
  }

  /// Setup ends by saying how to add the widget, "Search for Dusk and choose the wide one".
  @Test func theWidgetSetupSaysToAddIsInTheApp() throws {
    var ios = URL(fileURLWithPath: #filePath)
    while ios.lastPathComponent != "ios" { ios.deleteLastPathComponent() }
    let names = try FileManager.default.contentsOfDirectory(atPath: ios.path)
    let plists = names.map { ios.appendingPathComponent($0).appendingPathComponent("Info.plist") }
    let hasWidget = plists.contains {
      (try? String(contentsOf: $0, encoding: .utf8))?.contains("widgetkit-extension") == true
    }
    #expect(hasWidget, "no target in ios/ is a widget")
  }

  /// The clock is set back half an hour after a button was used.
  @Test func aButtonStillWorksAfterTheClockIsSetBack() async {
    let someone = await setUp()
    someone.wait(till: 23, 30)
    await someone.front()
    await urgent(someone)
    await someone.tap("again")
    someone.setClock(by: -20 * 60)
    await someone.front()
    await urgent(someone)
    #expect(someone.controls.contains(.tap("again")), "“Lock them again now” is greyed out")
  }

  private func urgent(_ someone: Someone) async {
    await someone.act(.choose("night", "unlock"))
    await someone.act(.choose("need", "urgent"))
    await someone.tap("close")
  }
}
