import Promises

/// Everything the app keeps on the phone, in the Keychain and with iPhone.
///
/// A new part's rows go in a file of its own, `SavedList+Plan.swift`, which imports Promises and ends in
/// `static let planRows: [Saved] = […]`. `ios/scripts/write-found.sh` adds them to the list.
extension Saved {
  public static let all =
    ours + (ours + windows).compactMap(\.waiting) + lock + friends + windows + phoneTest + earlier

  static let ours = app + found

  public static func owner(ofFileNamed name: String, in place: Place) -> Saved? {
    all.first { $0.place == place && $0.covers(fileNamed: name) }
  }

  // MARK: The app

  public static let plan = Saved(
    SavedFile(
      "plan.json", holds: "Your plan, your answers and the sleep times it was made from",
      writer: .plan, kept: .untilDeleted, aboutHealth: true), .kept, opens: .unlocked)
  /// So that a flight doesn't move the nights slept before it.
  public static let zones = Saved(
    SavedFile(
      "zones.json", holds: "Which time zones this iPhone has been in lately, and when",
      writer: .app, kept: .days(95)), .kept, opens: .unlocked)
  public static let homeWatched = Saved(
    SavedFile(
      "home", holds: "Home, as iPhone watches it for Only at home", writer: .app,
      kept: .untilDeleted), .places)
  public static let messages = Saved(
    SavedFile(
      "messages.json", holds: "What was said, when, and how it was answered", writer: .messages,
      kept: .days(60)), .kept)
  public static let evening = Saved(
    SavedFile(
      "evening.json", holds: "Your tasks for tomorrow, how long free time was and how it went",
      writer: .app,
      kept: .untilDeleted), .kept)
  public static let nights = Saved(
    SavedFile(
      "all-nights.json",
      holds: "Every night: when apps locked and unlocked, and how often you unlocked them",
      writer: .app, kept: .untilDeleted), .kept,
    ifUnsaved: .isLeft("Every opening fills it in again from the lock"))
  /// Out of backups: on a new iPhone no apps are chosen, so setup isn't finished there.
  public static let setup = Saved(
    SavedFile(
      "setup.json",
      holds: "How far you are in setup, and your answers: what keeps you up and when you sleep",
      writer: .app, kept: .untilDeleted, aboutHealth: true), .kept)
  public static let health = Saved(
    SavedFile(
      "health.json",
      holds: "That you were asked what happens to you at night, and never what you answered",
      writer: .app, kept: .untilDeleted, aboutHealth: true), .kept, opens: .unlocked)
  public static let night = Saved(
    SavedFile(
      "night.json", holds: "Who you chose to call first, and what the voice names",
      writer: .app, kept: .untilDeleted), .kept)
  public static let choices = Saved(
    SavedFile(
      "choices.json",
      holds: "How you arranged your home screen, the day you're back, and what you answered",
      writer: .app, kept: .untilDeleted, aboutHealth: true), .kept, opens: .unlocked)
  public static let sunday = Saved(
    SavedFile(
      "sunday.json", holds: "What you answered on a Sunday look at your plan", writer: .app,
      kept: .untilDeleted), .kept)
  public static let leaving = Saved(
    SavedFile(
      "leaving.json", holds: "When you usually leave home", writer: .app, kept: .untilDeleted),
    .kept)
  public static let roughDay = Saved(
    SavedFile(
      "bad-night.json", holds: "That you said you slept badly, and what you asked for that day",
      writer: .app, kept: .untilDeleted, aboutHealth: true), .kept)
  public static let alarm = Saved(
    SavedFile(
      "alarm.json",
      holds: "When you wake up on weekends, a morning you changed, and when a nap ends",
      writer: .app,
      kept: .untilDeleted), .kept)
  public static let zoneSaid = Saved(
    SavedFile(
      "zone-said.json", holds: "Which change of time zone you've been told of", writer: .app,
      kept: .untilDeleted), .kept)
  public static let keptTimes = Saved(
    SavedFile(
      "kept-times.json", holds: "Which times you said to keep where you put them", writer: .app,
      kept: .untilDeleted), .kept)
  public static let trials = Saved(
    SavedFile(
      "trials.json",
      holds: "Your 10-day tests: what you compared, when you fell asleep, and what you kept",
      writer: .app, kept: .untilDeleted, aboutHealth: true), .kept)
  public static let day = Saved(
    SavedFile(
      "day.json", holds: "Which calendar is work, and your 10-minute timer. Never an event",
      writer: .app, kept: .untilDeleted), .kept)
  public static let calendarAnswers = Saved(
    SavedFile(
      "calendar.json", holds: "What you said about your calendar, and what was said about it once",
      writer: .app, kept: .untilDeleted), .kept)
  /// Never on another iPhone, not even from a backup: what someone calls their friends stays on this one.
  public static let friendsList = Saved(
    SavedFile(
      "friends.json",
      holds: "Your friends, what you call them, their windows, and the notes and links between you",
      writer: .friends, kept: .untilDeleted), .kept,
    ifUnsaved: .isLeft(
      "Nothing is sent before it's saved, so the change is refused and they're told"))
  /// So a new iPhone starts with the same times. The only new file in a backup.
  public static let settings = Saved(
    SavedFile(
      "settings.json", holds: "Your usual lock times, the night's rules and daytime locks",
      writer: .app, kept: .untilDeleted, inBackup: true), .shared,
    ifUnsaved: .isLeft("Every opening writes it again from the lock"))
  public static let startNote = Saved(
    SavedFile(
      "start.json",
      holds: "That your earlier times and apps couldn't be read, until you've seen it",
      writer: .app, kept: .whileTrue), .shared)
  public static let erasing = Saved(
    SavedFile(
      "erasing.json", holds: "That you deleted everything, and what's left to do", writer: .app,
      kept: .whileTrue), .shared, opens: .always,
    goes: .later("It says what's left to do, or to tell you"),
    ifUnsaved: .isLeft("Deleting doesn't begin without it"))
  /// Made while there's room for it, so that on a full disk only its name has to change.
  static let eraseReady = Saved(
    SavedFile(
      "erasing-ready.json", holds: "An empty note, for when you delete everything", writer: .app,
      kept: .always), .shared, opens: .always,
    goes: .never("It's empty, and there so that deleting works on a full iPhone"),
    ifUnsaved: .isLeft("Every opening makes it again"))
  public static let told = Saved(
    SavedFile(
      "told.json", holds: "Which faults of the app itself you've been told about, and when",
      writer: .app, kept: .untilDeleted), .kept,
    ifUnsaved: .isLeft("It's kept in mind and tried again at every look"))
  /// Written with no waiting before anything else in the app runs, so not with a `SavedStore`.
  static let opening = Saved(
    SavedFile(
      "opening", holds: "Whether this version of the app opened properly the last few times",
      writer: .app, kept: .untilDeleted), .own, opens: .always,
    ifUnsaved: .isLeft("Every opening writes it"))
  static let upkeep = Saved(
    SavedFile(
      "upkeep.json", holds: "When the app last tidied its files, and what it doesn't try again",
      writer: .app, kept: .untilDeleted), .kept,
    ifUnsaved: .isLeft("The jobs work out again what's left"))
  /// Tells one iPhone from the next after a restore. It's random and says nothing else.
  public static let whichPhone = Saved(
    SavedFile(
      "phone.mark", holds: "A random word that says this is still the same iPhone", writer: .app,
      kept: .untilDeleted), .keychain)

  /// What the Home Screen's widget reads in place of the plan's file and the lock's.
  public static let widgetDay = Saved(
    SavedFile(
      "widget-day.json", holds: "The next week's lines and times, for the widget", writer: .app,
      kept: .whileTrue, aboutHealth: true), .kept,
    ifUnsaved: .isLeft("An old day could say what's no longer so: the next opening writes it anew"))
  public static let widgetAnswer = Saved(
    SavedFile(
      "widget-answer.json", holds: "Whether apps are locked, and until when, for the widget",
      writer: .lock, kept: .whileTrue), .kept, opens: .always)
  public static let friendsWidget = Saved(
    SavedFile(
      "friends-widget.json", holds: "Your friends\u{2019} names and windows, for the widget",
      writer: .friends, kept: .whileTrue), .kept,
    ifUnsaved: .isLeft("An old one could name someone since left: the next opening writes it anew"))
  static let friendsDrawing = Saved(
    SavedFile(
      "friends", holds: "The Friends widget's pictures of the hours to come, which iPhone holds",
      writer: .app, kept: .whileTrue), .widget)
  static let widgetDrawing = Saved(
    SavedFile(
      "evening", holds: "The widget's pictures of the hours to come, which iPhone holds",
      writer: .app, kept: .whileTrue), .widget)

  /// The one thing asked of iPhone's background work.
  public static let wake = Saved(
    SavedFile(
      "app.refresh", holds: "When iPhone should wake the app next", writer: .app,
      kept: .whileTrue), .tasks)

  public static let sharedWindow = Saved(
    SavedFile(
      "shared-window", holds: "A picture or film of your window, while you share it",
      writer: .app, kept: .whileTrue), .caches, .starting("shared-window"),
    ifUnsaved: .isLeft("It's made again when they tap share"))

  static let app = [
    sharedWindow,
    plan, zones, messages, evening, nights, setup, health, night, choices, sunday, leaving,
    keptTimes, zoneSaid, homeWatched, alarm, roughDay, trials, day, calendarAnswers, friendsList,
    settings,
    startNote, erasing,
    eraseReady, told, upkeep, opening, whichPhone, widgetDay, widgetDrawing,
    friendsWidget, friendsDrawing,
    wake,
    Saved(
      SavedFile(
        "alarms", holds: "The alarms and the 10-minute timer you set", writer: .messages,
        kept: .whileTrue),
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
  static let lockLine = Saved(
    SavedFile(
      "lock-line", holds: "When something was tapped on a locked app, for the app that opens next",
      writer: .lock, kept: .whileTrue), .kept, opens: .always)
  static let lockOut = Saved(
    SavedFile(
      "lock-out", holds: "When \u{201C}It\u{2019}s urgent\u{201D} last opened your apps",
      writer: .lock,
      kept: .whileTrue), .kept, opens: .always)
  static let lockAside = Saved(
    SavedFile(
      "lock.aside-", holds: "A lock file that couldn't be read", writer: .lock,
      kept: .untilDeleted), .kept, .starting("lock.aside-"), opens: .always)

  /// How the lock's own timers begin.
  public static let lockTimers = [
    "night.", "day.", "check.", "daycheck.", "end.", "tonight.", "relock.", "wait.", "midday",
    "retry.", "wayout.",
  ]
  /// What holds its apps shut: `lock`, `lock.1` and on. iPhone can't say which there are, so clearing
  /// them goes through every number the lock may use. iPhone allows 50 names in all.
  public static let lockShields = ["lock"] + (1...20).map { "lock.\($0)" }

  static let lock =
    [
      lockBook, lockSpare, lockBeside, lockLooking, lockLine, lockOut, widgetAnswer, lockAside,
      Saved(
        SavedFile("lock", holds: "Which apps are shut now", writer: .lock, kept: .whileTrue),
        .shields, .starting("lock"), opens: .always),
    ]
    + lockTimers.map {
      Saved(
        SavedFile($0, holds: "When to look at the lock again", writer: .lock, kept: .whileTrue),
        .timers, .starting($0), opens: .always)
    }

  // MARK: Friends

  /// The post office's word for its items in the Keychain.
  public static let postService = "post"

  static let postDevice = "post.device"

  /// What stays for as long as a box may be open: until the server has said it's closed or gone.
  static let waitsForBox = [
    synced("post.box", "Which box is yours, and which iPhone opens it"),
    synced("post.keys.", "The keys to your box", many: true),
    synced("post.off.", "That a box was closed", many: true),
    synced("post.closing.", "That a box is being closed", many: true),
    synced(
      "post.friend.", "That a friend may write to you, and their window. Not what you call them",
      many: true),
    synced("post.link.", "An invitation you sent", many: true),
    synced(
      "post.removed.", "A friend you removed, so an old note can't bring them back", many: true),
    Saved(
      SavedFile(
        postDevice, holds: "This iPhone's own key to the box, and which boxes you asked to close",
        writer: .friends,
        kept: .untilDeleted), .keychain,
      goes: .later("It says which boxes to close, for as long as one may be open")),
  ]

  static let friends =
    waitsForBox + [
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

  private static func synced(_ name: String, _ holds: String, many: Bool = false) -> Saved {
    Saved(
      SavedFile(name, holds: holds, writer: .friends, kept: .untilDeleted), .iCloudKeychain,
      many ? .starting(name) : nil,
      goes: .later("Closing your box takes it, or Friends on another iPhone of yours needs it"))
  }

  // MARK: Windows

  /// The word for gifts in the Keychain.
  public static let giftService = "gifts"

  public static let view = Saved(
    SavedFile(
      "view.json",
      holds: "The window in use, the ones you've tried, and what Apple says you've bought",
      writer: .windows, kept: .untilDeleted), .kept)

  static let windows = [
    given, view,
    Saved(
      SavedFile(
        "window-nights",
        holds: "How many nights count towards a free window, and the newest of them",
        writer: .windows, kept: .untilDeleted), .iCloudKeychain),
  ]

  /// Kept through deleting, because nothing could give it back.
  private static let given = Saved(
    SavedFile(
      "window-gift.",
      holds: "A window you were given or chose for free. Not who gave it, nor when you used it",
      writer: .windows, kept: .always), .iCloudKeychain, .starting("window-gift."),
    goes: .never("It's yours to keep, and Apple can't give it back"))

  /// What "Delete everything" never takes from someone, each with its reason.
  public static let outlasting = [given]
}
