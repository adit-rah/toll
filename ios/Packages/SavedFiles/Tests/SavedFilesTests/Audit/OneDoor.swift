import Foundation

/// Everything the app saves goes through its one `Filing`, which "Delete everything" shuts and which
/// keeps what couldn't be saved. When a test sends you here: take a `files: any Filing` where your part
/// is made, and open the file with it.
struct OneDoor {
  var sources: [Scan.Source]

  /// Files that write without it, and why that's right.
  static let apart: [String: String] = [
    "Packages/Trouble/Sources/Keeping/KeptFiles.swift": "It's the way itself",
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
    "TroubleDesk": "It's given the door",
  ]

  /// The lock is in no one's way, and nothing is in its. The rest isn't in this app, or only in the
  /// test that a person runs.
  static let outside = [
    "Packages/Lock/", "Monitor/", "Packages/PhoneTest/", "Packages/TollCore/", "Packages/TollData/",
    "Packages/TollFeatures/",
  ]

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
    let ways = try NSRegularExpression(pattern: Self.ways)
    let alone = Set(inside.filter { ways.isIn($0.code) }.map(\.path))
    let around = alone.subtracting(Self.apart.keys).sorted().map {
      "\($0) saves without the app's door: take `files: any Filing`, and open the file with it"
    }
    let gone = Set(Self.apart.keys).subtracting(alone).sorted().map {
      "\($0) doesn't save by itself any more, so it's no exception"
    }
    return try around + gone + unsaid(in: inside)
  }

  /// A type that goes straight to the disk when nobody says otherwise, and somebody didn't.
  private func unsaid(in sources: [Scan.Source]) throws -> [String] {
    let start = try NSRegularExpression(pattern: #"\binit\??\([^{}]*= PhoneDisk\(\)"#)
    let type = try NSRegularExpression(pattern: #"\b(?:struct|class|actor|extension) (\w+)"#)
    var types: Set<String> = []
    for source in sources {
      let code = source.code as NSString
      for range in start.matches(in: source.code, range: source.code.whole).map(\.range) {
        let before = type.matches(
          in: source.code, range: NSRange(location: 0, length: range.location))
        if let last = before.last { types.insert(code.substring(with: last.range(at: 1))) }
      }
    }
    types.subtract(["SavedStore", "PlainFiles", "KeptFiles"])
    let asked = types.subtracting(Self.free.keys)
    guard !asked.isEmpty else { return ["No type of the app's saves anything"] }
    let call = try NSRegularExpression(
      pattern: #"\b("# + asked.sorted().joined(separator: "|") + #")(?:<[^()]*?>)?\("#)
    let quiet = sources.flatMap { source in
      call.matches(in: source.code, range: source.code.whole).compactMap { match -> String? in
        let said = Scan.call(from: match.range.location, in: source.code as NSString)
        let words = (source.code as NSString).substring(with: said)
        if words.contains("files:") || words.contains("disk:") { return nil }
        let name = (source.code as NSString).substring(with: match.range(at: 1))
        return "\(source.path) makes a \(name) and doesn't say `files:`"
      }
    }
    return quiet
      + Set(Self.free.keys).subtracting(types).sorted().map { "\($0) needs no exception any more" }
  }
}

extension NSRegularExpression {
  fileprivate func isIn(_ text: String) -> Bool { firstMatch(in: text, range: text.whole) != nil }
}

extension String {
  fileprivate var whole: NSRange { NSRange(startIndex..., in: self) }
}
