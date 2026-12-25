import Foundation
import Look
import Testing

@testable import InvitePage

private let asked = ProcessInfo.processInfo.environment

/// Writes the page out to be put on a host, when asked to by name. A test and not a program, so that
/// nothing the app is built from can write these.
@Test(.enabled(if: asked["INVITE_PAGE_OUT"] != nil)) func writeThePage() throws {
  let folder = URL(
    fileURLWithPath: try #require(asked["INVITE_PAGE_OUT"]), isDirectory: true)
  let store = try #require(asked["INVITE_PAGE_STORE"].flatMap(URL.init(string:)))
  #expect(store.scheme == "https")
  let app = try #require(asked["INVITE_PAGE_APP"])
  for (path, text) in Site(store: store, app: app).files() {
    let file = folder.appendingPathComponent(path)
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(text.utf8).write(to: file)
  }
  for (source, path) in [(FontFile.url, "Figtree.ttf"), (FontFile.license, "OFL.txt")] {
    try Data(contentsOf: try #require(source)).write(to: folder.appendingPathComponent(path))
  }
}
