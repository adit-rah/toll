import Promises

/// Everything the app keeps on the phone, in the Keychain and with iPhone.
extension Saved {
  public static let all = app + lock + friends + phoneTest + earlier

  public static func owner(ofFileNamed name: String, in place: Place) -> Saved? {
    all.first { $0.place == place && $0.covers(fileNamed: name) }
  }

  // MARK: The app

  public static let plan = Saved(
    SavedFile(
      "plan.json", holds: "Your plan, your answers and the sleep times it was made from",
      writer: .plan, kept: .untilDeleted, aboutHealth: true), .kept, opens: .unlocked)
  public static let messages = Saved(
    SavedFile(
      "messages.json", holds: "What was said, when, and how it was answered", writer: .messages,
      kept: .days(60)), .kept)
  /// So a new iPhone starts with the same times. The only new file in a backup.
  public static let settings = Saved(
    SavedFile(
      "settings.json", holds: "Your usual lock times, the night's rules and daytime locks",
      writer: .app, kept: .untilDeleted, inBackup: true), .shared)
  public static let erasing = Saved(
    SavedFile(
      "erasing.json", holds: "That you deleted everything, and what's left to do", writer: .app,
      kept: .whileTrue), .shared, opens: .always)
  /// Tells one iPhone from the next after a restore. It's random and says nothing else.
  public static let whichPhone = Saved(
    SavedFile(
      "phone.mark", holds: "A random word that says this is still the same iPhone", writer: .app,
      kept: .untilDeleted), .keychain)

  static let app = [
    plan, messages, settings, erasing, whichPhone,
    Saved(
      SavedFile("alarms", holds: "The alarms you set", writer: .messages, kept: .whileTrue),
      .alarms, .unnamed),
    Saved(
      SavedFile(
        "message.", holds: "Notifications to come, and those still on the screen",
        writer: .messages, kept: .whileTrue), .notifications, .starting("message.")),
  ]

  // MARK: The lock

  public static let lockBook = Saved(
    SavedFile(
      "lock.json",
      holds: "Your chosen apps, lock times, places, tonight's lock and the last nights",
      writer: .lock, kept: .untilDeleted), .kept, opens: .always)
  public static let lockSpare = Saved(
    SavedFile(
      "lock-spare.json", holds: "When the lock that's on ends", writer: .lock, kept: .whileTrue),
    .kept, opens: .always)
  static let lockBeside = Saved(
    SavedFile(
      "lock-beside.json", holds: "Tonight's lock, while a newer version's file is there",
      writer: .lock, kept: .whileTrue), .kept, opens: .always)
  static let lockLooking = Saved(
    SavedFile(
      "lock-looking", holds: "That the lock is being looked at now", writer: .lock,
      kept: .whileTrue), .kept, opens: .always)
  static let lockAside = Saved(
    SavedFile(
      "lock.aside-", holds: "A lock file that couldn't be read", writer: .lock,
      kept: .untilDeleted), .kept, .starting("lock.aside-"), opens: .always)

  /// How the lock's own timers begin.
  public static let lockTimers = [
    "night.", "day.", "check.", "daycheck.", "end.", "tonight.", "relock.", "wait.", "midday",
    "retry.",
  ]
  /// What holds its apps shut: `lock.1`, `lock.2` and on. iPhone can't say which there are, so clearing
  /// them goes through every number the lock may use. iPhone allows 50 names in all.
  public static let lockShields = (1...20).map { "lock.\($0)" }

  static let lock =
    [
      lockBook, lockSpare, lockBeside, lockLooking, lockAside,
      Saved(
        SavedFile("lock.", holds: "Which apps are shut now", writer: .lock, kept: .whileTrue),
        .shields, .starting("lock."), opens: .always),
    ]
    + lockTimers.map {
      Saved(
        SavedFile($0, holds: "When to look at the lock again", writer: .lock, kept: .whileTrue),
        .timers, .starting($0), opens: .always)
    }

  // MARK: Friends

  /// The Keychain's word for everything the post office keeps.
  public static let boxKeys = "post.box"

  static let friends = [
    Saved(
      SavedFile(
        boxKeys, holds: "The keys to your box, and your friends' names and boxes",
        writer: .friends, kept: .untilDeleted), .iCloudKeychain),
    Saved(
      SavedFile(
        "post.removed.", holds: "A friend you removed, so an old note can't bring them back",
        writer: .friends, kept: .untilDeleted), .iCloudKeychain, .starting("post.removed.")),
    Saved(
      SavedFile(
        "post.device", holds: "This iPhone's own key to the box", writer: .friends,
        kept: .untilDeleted), .keychain),
    Saved(
      SavedFile(
        "post.outbox", holds: "Sealed notes waiting to be sent", writer: .friends,
        kept: .whileTrue), .keychain),
    Saved(
      SavedFile(
        "post.inbox", holds: "Notes from friends you haven't opened", writer: .friends,
        kept: .whileTrue), .keychain),
    Saved(
      SavedFile(
        "box", holds: "Sealed notes and where to deliver them. Nobody but you can read them",
        writer: .friends, kept: .days(98)), .server, .unnamed),
  ]

  /// Written with the post office's own names in the Keychain.
  public static let postService = "post"
}
