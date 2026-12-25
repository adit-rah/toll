import Foundation
import Promises
import StandIns
import TellUsPages
import Testing

@testable import StartKeepers

@MainActor struct TellUsKeeperTests {
  @Test func aLetterKnowsTheVersionsAndWhereItGoes() {
    let info = [
      "CFBundleShortVersionString": "1.0.39", "CFBundleVersion": "42",
      "TollSupportEmail": "us@example.com",
    ]
    var now = Snapshot.standIn()
    TellUsKeeper(.here { info[$0] }).fill(&now)
    let about = now.own[.thisApp]
    #expect(about?.app == "1.0.39 (42)" && about?.address == "us@example.com")
    #expect(about?.iOS.isEmpty == false)
  }

  @Test func withNoAddressThereIsNone() {
    #expect(ThisApp.here { $0 == "TollSupportEmail" ? "" : nil }.address == nil)
  }

  /// The address comes from the one settings file, through the app's own list.
  @Test func theAppIsGivenTheAddress() throws {
    let config = URL(filePath: #filePath).appending(path: "../../../../../Config").standardized
    let list = try String(contentsOf: config.appending(path: "App-Info.plist"), encoding: .utf8)
    #expect(list.contains("<key>TollSupportEmail</key>\n\t<string>$(TOLL_SUPPORT_EMAIL)</string>"))
  }
}
