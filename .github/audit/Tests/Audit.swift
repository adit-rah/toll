import UIKit
import XCTest

/// Apple's accessibility audit of every made-up scene, on an app already installed.
final class Audit: XCTestCase {
  @MainActor func testEveryScene() throws {
    continueAfterFailure = true
    let given = ProcessInfo.processInfo.environment
    let scenes = (given["SCENES"] ?? "new-list").split(separator: " ").map(String.init)
    let app = XCUIApplication(bundleIdentifier: "com.advan.toll")
    for scene in scenes {
      print("START|\(scene)")
      var arguments = ["-TollDemo", scene]
      if given["LARGEST"] == "1" {
        arguments += [
          "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ]
      }
      app.launchArguments = arguments
      app.launch()
      Thread.sleep(forTimeInterval: 2)
      let shot = XCTAttachment(screenshot: app.screenshot())
      shot.name = scene
      shot.lifetime = .keepAlways
      add(shot)
      let first = app.staticTexts.firstMatch
      print("PAGE|\(scene)|\(app.state.rawValue)|\(first.exists ? first.label : "")")
      do {
        try app.performAccessibilityAudit { issue in
          let element = issue.element
          let label = element.map { $0.label.replacingOccurrences(of: "\n", with: " ") } ?? ""
          let frame = element.map { NSCoder.string(for: $0.frame) } ?? ""
          let type = element.map { String($0.elementType.rawValue) } ?? ""
          print(
            "ISSUE|\(scene)|\(issue.auditType.rawValue)|\(issue.compactDescription)|\(label.prefix(60))|\(type)|\(frame)"
          )
          return true
        }
      } catch {
        print("FAILED|\(scene)|\(error)")
      }
      app.terminate()
      print("DONE|\(scene)")
    }
  }
}
