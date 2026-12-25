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
    #"\bSavedStore(<\w+>)?\("#, #"\.put\((?:[^()]|\([^()]*\))*\bopens:"#, #"\bTransitionLog\("#,
    #"\b(open|openat|creat)\((?:[^()]|\([^()]*\))*\bO_(CREAT|WRONLY|RDWR)"#,
    #"\b(Darwin|Glibc)\.(write|open|rename)\("#,
    #"\.set(Value)?\((?:[^()]|\([^()]*\))*\bforKey:"#, #"\bKeychain\(\)\.set\("#,
    #"\bKeychainSafe\("#, #"@AppStorage\b"#, #"@SceneStorage\b"#,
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
    /// What's typed as a name in the calls themselves.
    let typed: Set<String>
    let fileNames: [String]
    let code: String
  }

  /// The code without its comments, and then with nothing in its strings: what's in a string isn't a
  /// call, and neither is a choice someone can make.
  static func source(_ path: String, _ text: String) throws -> Source {
    let code = replace(text, by: "$1", #"("(?:\\.|[^"\\\n])*")|//[^\n]*|/\*[\s\S]*?\*/"#)
      .replacingOccurrences(of: "case rename(", with: "")
    let string = try NSRegularExpression(pattern: #""(?:\\.|[^"\\\n])*""#)
    let strings = string.matches(in: code, range: NSRange(code.startIndex..., in: code)).map(
      \.range)
    // As long as the code, so a place in one is the same place in the other.
    let bare = NSMutableString(string: code)
    for range in strings {
      bare.replaceCharacters(in: range, with: String(repeating: "\"", count: range.length))
    }
    let calls = try NSRegularExpression(pattern: writes.map { "(?:\($0))" }.joined(separator: "|"))
      .matches(in: bare as String, range: NSRange(location: 0, length: bare.length)).map {
        call(from: $0.range.location, in: bare)
      }
    let whole = NSString(string: code)
    let typed = strings.filter { string in
      calls.contains { NSLocationInRange(string.location, $0) }
    }.map { String(whole.substring(with: $0).dropFirst().dropLast()) }
    let names = try NSRegularExpression(pattern: fileName)
      .matches(in: code, range: NSRange(code.startIndex..., in: code))
      .map { whole.substring(with: $0.range(at: 1)) }
    return Source(
      path: path, calls: calls.count, typed: Set(typed), fileNames: names, code: code)
  }

  /// To the bracket that closes it.
  private static func call(from start: Int, in code: NSString) -> NSRange {
    var depth = 0
    for index in start..<code.length {
      switch code.character(at: index) {
      case 0x28: depth += 1
      case 0x29:
        depth -= 1
        if depth == 0 { return NSRange(location: start, length: index - start) }
      default: break
      }
    }
    return NSRange(location: start, length: code.length - start)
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
