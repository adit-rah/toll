import Foundation
import Testing
import Words

private let ios = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../../..").standardized

@Test func theExtensionsTakeTheirShownNameFromTheSetting() throws {
  let project = try String(
    contentsOf: ios.appending(path: "Toll.xcodeproj/project.pbxproj"), encoding: .utf8)
  let typed = project.split(separator: "\n").filter {
    $0.contains("INFOPLIST_KEY_CFBundleDisplayName") && !$0.contains("$(APP_")
  }
  #expect(typed == [])
}
