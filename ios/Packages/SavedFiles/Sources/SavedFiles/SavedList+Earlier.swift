import EarlierFiles
import Promises

/// What the app before this one left, and what's only in a test build. The earlier files are read and
/// never written.
extension Saved {
  static let earlier = earlierFiles + earlierKeychain + earlierWithiPhone

  private static let earlierFiles: [Saved] =
    [
      file(EarlierNames.state, "Apps, lock times, places, tonight and unlocks"),
      file(
        "state.unreadable-", "A copy of that file from when it couldn't be read",
        many: true),
      file(
        "state.partial-", "A copy from when part of it couldn't be read", many: true
      ),
      file("state.v", "A copy from before an update", many: true),
      file(EarlierNames.windows, "When apps lock and unlock"),
      file("transitions.jsonl", "When apps locked and unlocked"),
      file(EarlierNames.nights, "Each night's lock, and sleep from Apple Health", health: true),
      file("model.json", "What was worked out from those nights", health: true),
      file("store.jsonl", "What was bought"),
      file("ledger-readback.txt", "How many nights came back from the Keychain"),
      file(EarlierNames.ended, "That you ended the earlier lock"),
      file("gate-state.json", "Left by the first version", age: .leftOver),
      file("spool.jsonl", "Left by the first version", age: .leftOver),
      file("tokens.json", "Left by the first version", age: .leftOver),
      file("setup-draft.json", "Setup, half done", health: true, in: .own),
      file(
        "toll.sqlite", "Left by the first version", many: true, in: .own,
        age: .leftOver),
    ]

  private static let earlierKeychain: [Saved] = [
    key(EarlierNames.setUpHere, "When setup was finished"),
    key(EarlierNames.setUpHere, "When setup was finished", in: .iCloudKeychain),
    key(EarlierNames.nightsByYear, "Each night's lock, one item a year", many: true),
    key(
      EarlierNames.nightsByYear, "Each night's lock, one item a year", many: true,
      in: .iCloudKeychain),
    key("nights.keep", "Whether to keep those nights"),
    key("nights.keep", "Whether to keep those nights", in: .iCloudKeychain),
    key("sessionToken", "Left by the first version", age: .leftOver),
    key("deviceId", "Left by the first version", age: .leftOver),
  ]

  private static let earlierWithiPhone: [Saved] =
    [
      other("appearance", "Light or dark", .choices, inBackup: true),
      other("askedAlways", "That it asked to use your location", .choices, inBackup: true),
      other("dusk.sky.seen", "That a picture was seen", .choices, inBackup: true),
      other(EarlierNames.places, "The places it watched", .places),
      other(EarlierNames.task, "When to look at the App Store again", .tasks),
    ]
    + EarlierNames.shields.map {
      other($0, "Which apps were shut", .shields, age: $0 == "blocks" ? .leftOver : .earlier)
    }
    + EarlierNames.timers.map {
      other(
        $0, "When apps lock and unlock", .timers, many: true,
        age: $0 == "sleep." ? .leftOver : .earlier)
    }
    + EarlierNames.reminders.map { other($0, "Reminders to come", .notifications, many: true) }

  /// Every name that may hold apps shut.
  public static let shieldNames = lockShields + EarlierNames.shields

  // MARK: The test build

  /// The app's last steps. It's a page for developers that writes it, and it never reads it to decide
  /// anything.
  public static let diary = test(
    "what-happened.txt", "The last things a test build did, by name and time, to send", .caches)

  static let phoneTest: [Saved] = [
    diary,
    test("phone-test/entries.txt", "Answers in a test build", .shared),
    test("phone-test/", "What a test build has to remember", .shared, many: true),
    test("phone-test-probe", "One word, to see if a file can be written", .shared),
    test("phone-test.txt", "The answers of a test build, to send", .own),
    test("phone-test.sync", "One word, to see if an item can be saved", .iCloudKeychain),
    test("phonetest.", "Timers in a test build", .timers, many: true),
    test("phonetest", "A test notification", .notifications),
    test("phonetest", "Where a test build tried a place", .places),
  ]

  /// The earlier app had most of them in a backup. The first launch takes them out.
  private static func file(
    _ name: String, _ holds: String, health: Bool = false, many: Bool = false,
    in place: Place = .shared, age: Age = .earlier
  ) -> Saved {
    let kept = SavedFile(
      name, holds: holds, writer: .app, kept: .untilDeleted, aboutHealth: health)
    return Saved(kept, place, many ? .starting(name) : nil, age: age)
  }

  private static func key(
    _ name: String, _ holds: String, many: Bool = false, in place: Place = .keychain,
    age: Age = .earlier
  ) -> Saved {
    other(name, holds, place, many: many, age: age)
  }

  private static func other(
    _ name: String, _ holds: String, _ place: Place, inBackup: Bool = false, many: Bool = false,
    age: Age = .earlier
  ) -> Saved {
    Saved(
      SavedFile(name, holds: holds, writer: .app, kept: .untilDeleted, inBackup: inBackup), place,
      many ? .starting(name) : nil, age: age)
  }

  private static func test(
    _ name: String, _ holds: String, _ place: Place, many: Bool = false
  ) -> Saved {
    Saved(
      SavedFile(name, holds: holds, writer: .app, kept: .untilDeleted), place,
      many ? .starting(name) : nil, ifUnsaved: .isLeft("Only a test build has it"))
  }
}
