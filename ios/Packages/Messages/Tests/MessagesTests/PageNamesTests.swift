import Foundation
import Testing

/// Pages are named in `MessagePage` and nowhere else, so the app's own test can check them all.
struct PageNamesTests {
  @Test func noPageIsNamedByHand() throws {
    var sources = URL(fileURLWithPath: #filePath)
    for _ in 0..<3 { sources.deleteLastPathComponent() }
    sources.appendPathComponent("Sources/Messages")
    let files = FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil)
    let swift = (files?.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
    #expect(swift.count > 10)
    let byHand = try swift.filter {
      try $0.lastPathComponent != "MessagePage.swift"
        && String(contentsOf: $0, encoding: .utf8).contains("PageID(\"")
    }
    #expect(byHand.map(\.lastPathComponent) == [])
  }
}
