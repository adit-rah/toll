import Foundation
import Testing
import Words

@Test func noSharedSentenceKeepsTheRealNameOrBreaksARule() {
  #expect(WordCheck.findings(in: SharedWords.self) == [])
}

@Test func aSentenceThatSpellsTheNameIsFound() {
  struct Book: WordBook {
    init(name: AppName) {}
    var lines: [Line] { [Line(.init("Pause \(AppName.current)"), .button)] }
  }
  #expect(WordCheck.findings(in: Book.self).map(\.fault) == [.oldName])
}

@Test func theBookListsEverySentenceSharedWordsCanSay() throws {
  let source = try read("Sources/Words/SharedWords.swift")
  let parts = source.components(separatedBy: "public var lines: [Line]")
  let listed = try #require(parts.last)
  let declared = parts[0].matches(of: /public (?:var|func) (\w+)[^\n]*Phrase\??/).map { $0.1 }
  #expect(declared.count > 60)
  // These only pick among sentences already listed.
  let picks = ["windowName", "limit"]
  let missing = declared.filter { !picks.contains(String($0)) && !listed.contains($0) }
  #expect(missing == [])
}

/// The name under the icon and in Apple's questions is a build setting; this keeps it the same name.
@Test func theBuildSettingAndTheCodeAgreeOnTheName() throws {
  let settings = try read("../../Config/Base.xcconfig")
  #expect(settings.contains("\nAPP_NAME = \(AppName.current.text)\n"))
  let plist = try read("../../Config/App-Info.plist")
  #expect(!plist.contains(AppName.current.text))
  #expect(plist.contains("$(APP_NAME)"))
}

private func read(_ path: String) throws -> String {
  let package = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../..")
  return try String(contentsOf: package.appending(path: path).standardized, encoding: .utf8)
}
