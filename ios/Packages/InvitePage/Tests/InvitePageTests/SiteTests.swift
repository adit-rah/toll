import Foundation
import Promises
import Testing
import Words

@testable import InvitePage

private let store = URL(string: "https://example.invalid/app?a=1&b=2")
private func site() throws -> [String: String] {
  Site(store: try #require(store), app: "TEAM.example.app").files()
}
private func pages() throws -> [String: String] {
  try site().filter { $0.key.hasSuffix(".html") }
}

@Test func theWordsKeepTheRules() {
  #expect(WordCheck.findings(in: InvitePageWords().lines) == [])
}

@Test func everyLookALinkCanNameHasAPage() throws {
  let looks = Site.windows.count * WindowLook.Shape.allCases.count * WindowLook.Frame.allCases.count
  #expect(try pages().count == looks + 1)
  #expect(try site()["roofs/panes/white.html"] != nil)
}

@Test func theWindowsAreThoseThatCanBeDrawn() throws {
  let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("../../../Windows/Sources/WindowEngine/Resources")
  let drawn = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    // The other file there is the catalog of stars.
    .filter { $0.hasSuffix(".json") && $0 != "stars.json" }.map { String($0.dropLast(5)) }
  #expect(Set(Site.windows) == Set(drawn))
}

@Test func noPageRunsAnythingOrFetchesFromAnywhereElse() throws {
  for (path, page) in try pages() {
    let low = page.lowercased()
    for banned in [
      "<script", "javascript:", "<iframe", "<object", "<embed", "<form", "<img", "@import",
    ] {
      #expect(!low.contains(banned), "\(banned) in \(path)")
    }
    #expect(low.firstMatch(of: /\son[a-z]+\s*=/) == nil, "a handler in \(path)")
    // The only addresses: where to get the app, and what names the picture's format.
    let addresses = page.matches(of: /https?:\/\/[^"<) ]+/).map { String($0.output) }
    #expect(
      Set(addresses) == ["https://example.invalid/app?a=1&amp;b=2", "http://www.w3.org/2000/svg"])
    #expect(page.contains("default-src 'none'"))
  }
  #expect(try site()["_headers"]?.contains("default-src 'none'") == true)
  #expect(try site()["style.css"]?.contains("http") == false)
}

@Test func thePictureIsTheWindowTheLinkNames() throws {
  let files = try site()
  let pictures = try Site.windows.map { window in
    try #require(files["\(window)/plain/night.html"]).firstMatch(of: /<svg.*<\/svg>/)?.output
  }
  #expect(Set(pictures.map { $0.map(String.init) ?? "" }).count == Site.windows.count)
}

@Test func thePageSaysNoNameAndAsksForNothing() throws {
  let page = try #require(try pages()["sea/arch/wood.html"])
  #expect(page.contains("A friend hung a window for\u{a0}you."))
  #expect(!page.contains("<input"))
}

@Test func theAppIsNamedToIPhoneForItsLinks() throws {
  let file = try #require(try site()[".well-known/apple-app-site-association"])
  let read = try JSONSerialization.jsonObject(with: Data(file.utf8))
  #expect((read as? [String: Any])?["applinks"] != nil)
  #expect(file.contains("TEAM.example.app"))
}
