import AllPages
import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import TryPages

private let repo = (0..<6).reduce(URL(filePath: #filePath)) { url, _ in
  url.deletingLastPathComponent()
}

private func text(_ path: String) throws -> String {
  try String(contentsOf: repo.appending(path: path), encoding: .utf8)
}

/// The pages `ios/scripts/render.sh` draws as `looks`, built as the app's render builds them.
@MainActor @Suite struct LooksTests {
  private func pages() async throws -> [(line: String, page: Page)] {
    let lines = try text("ios/scripts/looks.txt").split(separator: "\n")
      .filter { !$0.hasPrefix("#") }.map { $0.replacingOccurrences(of: "big ", with: "") }
    var made: [(line: String, page: Page)] = []
    for line in lines {
      let halves = line.split(separator: ":", maxSplits: 1).map(String.init)
      // As the app reads it: without the `new-` it draws the name and no page.
      try #require(halves[0].hasPrefix("new-"), "\(line)")
      let scenario = try #require(Scenario(String(halves[0].dropFirst(4))), "\(line)")
      let app = StandInApp(scenario) { Date(timeIntervalSince1970: 1_798_068_000) }
      let now = app.snapshot()
      var journey = try #require(Journey(AllPages.list, at: scenario.page, now), "\(line)")
      if halves.count > 1 { try await tap(halves[1], &journey, app, line) }
      made.append((line, try #require(journey.page(app.snapshot()), "\(line)")))
    }
    return made
  }

  /// A step such as `tap --label "Stop"`, on the button that says so.
  private func tap(
    _ step: String, _ journey: inout Journey, _ app: StandInApp, _ line: String
  ) async throws {
    let label = try #require(
      step.split(separator: "\"").dropFirst().first.map(String.init), "\(line)")
    let page = try #require(journey.page(app.snapshot()), "\(line)")
    let button = try #require(buttons(in: page).first { $0.label.text == label }, "\(line)")
    var steps = journey.tap(.tap(button.id), app.snapshot())
    // A tap asks iPhone for a couple of things at most, and then it's done.
    for _ in 0..<5 where !steps.isEmpty {
      if let answer = await app.carryOut(steps.removeFirst()) {
        steps += journey.tap(answer, app.snapshot())
      }
    }
  }

  private func buttons(in value: Any) -> [PageButton] {
    if let button = value as? PageButton { return [button] }
    return Mirror(reflecting: value).children.flatMap { buttons(in: $0.value) }
  }

  private func name(_ part: Part) -> String {
    Mirror(reflecting: part).children.first?.label ?? "\(part)"
  }

  @Test func everyPartIsOnOne() async throws {
    let source = try text("ios/Packages/Promises/Sources/Promises/Pages/Part.swift")
    let enumBody = try #require(
      source.components(separatedBy: "public enum Part:").last?.components(separatedBy: "\n}").first
    )
    let declared = enumBody.split(separator: "\n").compactMap { line -> String? in
      guard line.hasPrefix("  case ") else { return nil }
      return String(line.dropFirst(7).prefix { $0.isLetter })
    }
    #expect(declared.count > 30, "Part.swift isn't read right")
    let shown = Set(try await pages().flatMap { $0.page.parts.map(name) })
    #expect(Set(declared).subtracting(shown) == [], "add a page with it to ios/scripts/looks.txt")
  }

  @Test func everyLayoutAndTimeIsThere() async throws {
    let pages = try await pages()
    for layout in [Page.Layout.list, .above, .whole, .home] {
      #expect(pages.contains { $0.page.layout == layout }, "\(layout)")
    }
    for light in [Page.Light.usual, .awakeAtNight, .paper] {
      #expect(pages.contains { $0.page.light == light }, "\(light)")
    }
    for word in ["+0900", "+locked", "+0114"] {
      #expect(pages.contains { $0.line.contains(word) }, "\(word)")
    }
  }
}
