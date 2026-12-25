import Foundation
import Testing

/// What taking the earlier screens out left behind. These read the source, since the app's own files
/// don't build on Linux. Each fails until what it names is fixed.
struct BreakerTests {
  /// "End the old lock" can be tapped twice, and only one location monitor of a name may be open in
  /// the app at a time.
  @Test func endingTheOldLockTwiceOpensOneMonitor() throws {
    let monitor = try file("Packages/TollData/Sources/TollData/Location/PlaceMonitor.swift")
    let button = try file("Packages/Next/Sources/Next/TryList.swift")
    #expect(monitor.contains("static let shared") || button.contains(".disabled("))
  }

  /// A test with nothing left to expect passes whatever the app does.
  @Test func theMoonsTestsExpectSomething() throws {
    let url = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "SkyArtTests.swift")
    guard let text = try? String(contentsOf: url, encoding: .utf8) else { return }
    #expect(text.contains("#expect"))
  }

  private func file(_ path: String) throws -> String {
    var ios = URL(filePath: #filePath)
    for _ in 0..<5 { ios.deleteLastPathComponent() }
    return try String(contentsOf: ios.appending(path: path), encoding: .utf8)
  }
}
