import Foundation
import Testing
import Words

private let ios = URL(filePath: #filePath).deletingLastPathComponent()
  .appending(path: "../../../..").standardized

/// Changing the name must change what the shipped app says, not only Apple's questions.
/// Off because the rule changed: the name is one value in the new parts only. TollCore's words are
/// today's app, which keeps its name until the parts replace it.
@Test(.disabled("TollCore's Copy is today's app: it keeps its own name until it's removed"))
func noSentenceInTheShippedAppSpellsTheName() throws {
  let folder = ios.appending(path: "Packages/TollCore/Sources/TollCore/Copy")
  let spelled = try FileManager.default.contentsOfDirectory(atPath: folder.path).flatMap { file in
    try String(contentsOf: folder.appending(path: file), encoding: .utf8)
      .split(separator: "\n")
      .filter { !$0.drop(while: \.isWhitespace).hasPrefix("//") }
      .filter { $0.contains("\"") && $0.contains(AppName.current.text) }
      .map { "\(file): \($0.trimmingCharacters(in: .whitespaces))" }
  }
  #expect(spelled == [])
}

@Test func theExtensionsTakeTheirShownNameFromTheSetting() throws {
  let project = try String(
    contentsOf: ios.appending(path: "Toll.xcodeproj/project.pbxproj"), encoding: .utf8)
  let typed = project.split(separator: "\n").filter {
    $0.contains("INFOPLIST_KEY_CFBundleDisplayName") && !$0.contains("$(APP_")
  }
  #expect(typed == [])
}
