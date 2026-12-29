import Foundation

/// Everything the app saves goes through its one `Filing`, which "Delete everything" shuts and which
/// keeps what couldn't be saved. When a test sends you here: take a `files: any Filing` where your part
/// is made, and open the file with it.
struct OneDoor {
  var sources: [Scan.Source]

  /// Files that write without it, and why that's right.
  static let apart: [String: String] = [
    "Packages/Trouble/Sources/Keeping/KeptFiles.swift": "It's the way itself",
    "Packages/Windows/Sources/WindowsOnPhone/ShareFiles.swift":
      "A picture or film to share holds nothing of theirs, and is gone when the sheet closes",
    ours + "Filing.swift": "It's the way itself, for a part that's tried alone",
    ours + "Disk.swift": "It's what's behind the door",
    ours + "DeleteEverything.swift": "It writes while the door is shut",
    ours + "Jobs/Upkeep.swift": "It's given the door's disk",
    "Packages/Start/Sources/StartDevice/PhoneUpkeep.swift":
      "It gives the door's disk, and only writes the same again in today's shape",
    "Packages/Start/Sources/StartDevice/TroubleDesk.swift":
      "It takes the door at every write, and tries again by itself",
    "Packages/Trouble/Sources/OpeningOnPhone/NoteFile.swift":
      "It's written before there's any part, and says nothing of theirs",
    "Packages/PlanEngine/Sources/PlanEngineDevice/PlanFile.swift":
      "Nothing in the app makes one: plan.json goes through `GatedPlan`",
  ]

  /// Types that can be made without saying which way they save, and why that's right.
  static let free: [String: String] = [
    "EarlierFolder": "It only reads",
    "DeleteEverything": "It writes while the door is shut",
    "GatedPlan": "Its gate has the door",
  ]

  /// The lock is in no one's way, and nothing is in its. The rest isn't in this app, or only in the
  /// test that a person runs.
  static let outside = ["Packages/Lock/", "Monitor/", "Packages/PhoneTest/"]

  private static let ours = "Packages/SavedFiles/Sources/SavedFiles/"

  private static let ways =
    [
      #"(?<!= )\bPhoneDisk\("#, #"\bSavedStore(?:<\w+>)?\("#, #"\.write\(\s*to"#,
      #"\bFileHandle\(\s*for(?:Writing|Updating)"#,
      #"\b(?:createFile|moveItem|copyItem|linkItem|replaceItemAt|createSymbolicLink|rename|fopen)\("#,
      #"\bopen(?:at)?\([^{}]*?\bO_(?:CREAT|WRONLY|RDWR)"#, #"\bUserDefaults\.standard\.set"#,
      #"@(?:App|Scene)Storage\b"#,
    ].joined(separator: "|")

  func faults() throws -> [String] {
    let inside = sources.filter { source in !Self.outside.contains(where: source.path.hasPrefix) }
    let types = try Self.straight(in: inside)
    let alone = try Self.alone(in: inside)
    let gone = Set(Self.apart.keys).subtracting(alone).sorted().map {
      "\($0) doesn't save by itself any more, so it's no exception"
    }
    let needless = Set(Self.free.keys).subtracting(types).sorted().map {
      "\($0) needs no exception any more"
    }
    return try Self.around(inside, types) + gone + needless
  }

  /// What in `sources` goes around the door. `types` are those that go straight to the disk when nobody
  /// says otherwise.
  static func around(_ sources: [Scan.Source], _ types: Set<String>) throws -> [String] {
    let alone = try alone(in: sources).subtracting(apart.keys).sorted().map {
      "\($0) saves without the app's door: take `files: any Filing`, and open the file with it"
    }
    let asked = types.subtracting(free.keys).sorted().joined(separator: "|")
    let call = try NSRegularExpression(pattern: #"\b("# + asked + #")(?:<[^()]*?>)?\("#)
    let quiet = sources.flatMap { source in
      let code = source.code as NSString
      return call.matches(in: source.code, range: source.code.whole).compactMap {
        match -> String? in
        let words = code.substring(with: Scan.call(from: match.range.location, in: code))
        if words.contains("files:") || words.contains("disk:") { return nil }
        return "\(source.path) makes \(code.substring(with: match.range(at: 1))) without `files:`"
      }
    }
    return alone + quiet
  }

  private static func alone(in sources: [Scan.Source]) throws -> Set<String> {
    let ways = try NSRegularExpression(pattern: ways)
    return Set(
      sources.filter { ways.firstMatch(in: $0.code, range: $0.code.whole) != nil }.map(\.path))
  }

  static func straight(in sources: [Scan.Source]) throws -> Set<String> {
    let start = try NSRegularExpression(pattern: #"\binit\??\([^{}]*= PhoneDisk\(\)"#)
    let type = try NSRegularExpression(pattern: #"\b(?:struct|class|actor|extension) (\w+)"#)
    var types: Set<String> = []
    for source in sources where source.code.contains("= PhoneDisk()") {
      let code = source.code as NSString
      for place in start.matches(in: source.code, range: source.code.whole).map(\.range.location) {
        let before = type.matches(in: source.code, range: NSRange(location: 0, length: place))
        // The one that's still open there, and not one inside it that ended.
        let around = before.last { match in
          let between = NSRange(
            location: match.range.location, length: place - match.range.location)
          let text = code.substring(with: between)
          return text.count { $0 == "{" } > text.count { $0 == "}" }
        }
        if let around { types.insert(code.substring(with: around.range(at: 1))) }
      }
    }
    return types.subtracting(["SavedStore", "PlainFiles", "KeptFiles"])
  }
}

extension String {
  fileprivate var whole: NSRange { NSRange(startIndex..., in: self) }
}
