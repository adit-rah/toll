import Foundation
import Testing

/// Finds every place in the code that writes something down or leaves something with iPhone.
struct Scan {
  /// Any one of these in a file is a write. A new way of keeping something belongs here.
  static let writes: [String] = [
    #"\.write\(\s*to(File)?:"#, #"\bFileHandle\(\s*for(Writing|Updating)"#, #"\bcreateFile\("#,
    #"\b(moveItem|copyItem|linkItem|replaceItemAt|createSymbolicLink)\("#, #"\brename\("#,
    #"\bfopen\("#, #"\bNSKeyedArchiver\b"#, #"\bsqlite3_open"#, #"\bModelContainer\("#,
    #"\bNSPersistentContainer\("#, #"\bOutputStream\("#,
    #"\bAppGroup\.file\("#, #"\bCoordinatedFile\.(append|change|update)\("#, #"\bStateFile<\w+>\("#,
    #"\bSavedStore(<\w+>)?\("#, #"\bPhoneDisk\(\)\.put"#,
    #"\.set\([^\n]*forKey:"#, #"@AppStorage\b"#, #"@SceneStorage\b"#,
    #"\bNSUbiquitousKeyValueStore\b"#, #"\bSecItem(Add|Update)\("#, #"\bkeychain\.set\("#,
    #"\bManagedSettingsStore\("#, #"\.startMonitoring\("#, #"\bCLMonitor\("#,
    #"\bUNNotificationRequest\("#, #"\bAlarmManager\.shared\.schedule\("#,
    #"\bBGTaskScheduler\.shared\.submit\("#, #"\bEK(Reminder|Event)\("#,
    #"\bActivity(<[^>]*>)?\.request\("#,
    #"\bStaticConfiguration\("#, #"\bAppIntentConfiguration\("#, #"\bUIPasteboard\b"#,
  ]

  /// A name that looks like a file's.
  static let fileName =
    #""([^"\n]*\.(json|jsonl|txt|plist|sqlite|db|csv|log|dat|bin|archive|new))""#

  struct Source {
    /// From `ios/`.
    let path: String
    let calls: Int
    let fileNames: [String]
    let code: String
  }

  /// The code without its comments, and then with nothing in its strings: what's in a string isn't a
  /// call, and neither is a choice someone can make.
  static func source(_ path: String, _ text: String) throws -> Source {
    let code = replace(text, by: "$1", #"("(?:\\.|[^"\\\n])*")|//[^\n]*|/\*[\s\S]*?\*/"#)
    let bare = replace(code, by: "\"\"", #""(?:\\.|[^"\\\n])*""#)
      .replacingOccurrences(of: "case rename(", with: "")
    let calls = try NSRegularExpression(pattern: writes.map { "(?:\($0))" }.joined(separator: "|"))
      .numberOfMatches(in: bare, range: NSRange(bare.startIndex..., in: bare))
    let names = try NSRegularExpression(pattern: fileName)
      .matches(in: code, range: NSRange(code.startIndex..., in: code))
      .compactMap { Range($0.range(at: 1), in: code).map { String(code[$0]) } }
    return Source(path: path, calls: calls, fileNames: names, code: code)
  }

  private static func replace(_ text: String, by new: String, _ pattern: String) -> String {
    text.replacingOccurrences(of: pattern, with: new, options: .regularExpression)
  }

  /// `ios/` in the checkout this test is in.
  static var ios: URL {
    if let other = ProcessInfo.processInfo.environment["SAVED_FILES_IOS"] {
      return URL(filePath: other)
    }
    return (0..<6).reduce(URL(filePath: #filePath)) { url, _ in url.deletingLastPathComponent() }
  }

  /// Every line of the app and its extensions. Tests, tools and stand-ins never run on a phone.
  static func everything(in ios: URL) throws -> [Source] {
    let files = try #require(
      FileManager.default.enumerator(at: ios, includingPropertiesForKeys: nil))
    var found: [Source] = []
    let start = ios.standardizedFileURL.path + "/"
    for case let url as URL in files {
      let path = String(url.standardizedFileURL.path.dropFirst(start.count))
      if [".build", "Tests", "StandIns", "scripts", "ci_scripts"].contains(url.lastPathComponent) {
        files.skipDescendants()
        continue
      }
      guard url.pathExtension == "swift", url.lastPathComponent != "Package.swift" else { continue }
      found.append(try source(path, String(contentsOf: url, encoding: .utf8)))
    }
    return found
  }
}
