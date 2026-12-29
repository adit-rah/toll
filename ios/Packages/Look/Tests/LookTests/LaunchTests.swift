import Foundation
import Testing

@testable import Look

@Suite struct LaunchTests {
  @Test func theLaunchScreenAndTheWaitAreTheSameGroundInLightAndDark() throws {
    var ios = URL(filePath: #filePath)
    for _ in 0..<5 { ios.deleteLastPathComponent() }
    let file = ios.appending(path: "App/Assets.xcassets/LaunchBackground.colorset/Contents.json")
    let set = try #require(
      JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
    let colors = try #require(set["colors"] as? [[String: Any]])
    // One color and no other appearance: dark has nothing of its own.
    #expect(colors.count == 1)
    let parts = try #require(
      (colors[0]["color"] as? [String: Any])?["components"] as? [String: String])
    let hex = try ["red", "green", "blue"].map { try #require(parts[$0]).dropFirst(2) }.joined()
    let ground = try #require(UInt32(hex, radix: 16))
    #expect(Colors.launchGround == RGB(ground))
  }
}
