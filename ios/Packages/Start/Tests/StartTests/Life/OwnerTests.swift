import Foundation
import Promises
import Testing

/// An iPhone set up by v0.4.0 or v0.4.1, where no chosen app was ever kept, updated to this.
@MainActor @Suite struct OwnerTests {
  @Test(arguments: ["v40-b", "v41-b"])
  func appsChosenAfterUpdatingLockAndOpen(_ files: String) async throws {
    let someone = Someone(on: try SimPhone.owner(files))
    await someone.launch()
    await someone.tap("apps")
    someone.wait(till: 23, 5)
    #expect(someone.iPhone.isShut)
    await someone.launch()
    #expect(someone.iPhone.isShut)
    someone.wait(till: 7, 5)
    #expect(!someone.iPhone.isShut)
  }

  /// Setup was left on the apps page: back out of it, choose apps and times, and open again.
  @Test(arguments: ["v40-a", "v41-a"])
  func chosenAppsAreNotAskedForAgain(_ files: String) async throws {
    let someone = Someone(on: try SimPhone.owner(files))
    await someone.launch()
    someone.back()
    await someone.tap("apps")
    await someone.tap("times")
    await someone.tap("save")
    #expect(someone.status.state == .open)
    await someone.launch()
    #expect(someone.pageID.rawValue != "setup-apps")
  }

  /// Apps chosen in setup, then closed at “Here’s your plan”, opened again
  /// and backed out of. Nobody paused anything.
  @Test(arguments: ["v40-a", "v41-a"])
  func homeDoesNotSayTheyPausedIt(_ files: String) async throws {
    let someone = Someone(on: try SimPhone.owner(files))
    await someone.launch()
    await someone.tap("choose")
    await someone.tap("choose")
    #expect(someone.pageID.rawValue == "setup-plan")
    await someone.launch()
    someone.back()
    #expect(someone.page?.shown.contains("Until you turn it back on.") == false)
  }

  /// In the app each opens a page that says “Not built yet”.
  @Test(arguments: ["window", "friends"])
  func aRowInSettingsOpensAPage(_ row: String) async throws {
    let someone = Someone(on: try SimPhone.owner("v41-b"))
    await someone.launch()
    someone.open(PageID("settings"))
    await someone.tap(row)
    #expect(someone.pageID.rawValue != "settings")
  }
}
