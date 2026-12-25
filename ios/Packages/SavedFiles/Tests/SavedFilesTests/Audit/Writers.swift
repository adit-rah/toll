@testable import SavedFiles

/// All code that writes something down, and what. When a test sends you here: say what the new code
/// writes, how long it's kept, whether it's in a backup and whether it's about health in `SavedList`,
/// then add the file here with the number of writes it makes.
struct Writer {
  /// From `ios/`.
  let path: String
  /// Writes in the file. One more needs another look at the list.
  let calls: Int
  let writes: Set<String>

  init(_ path: String, _ calls: Int, _ writes: Set<String>) {
    self.path = path
    self.calls = calls
    self.writes = writes
  }

  static let all: [Writer] = [
    Writer("Packages/Start/Sources/StartDevice/PlaceMonitor.swift", 1, ["places/places"]),
    Writer("Packages/PlanEngine/Sources/PlanEngineDevice/PlanFile.swift", 2, ["kept/plan.json"]),
    // Keeps what `Messenger` says was said, and that something was lost until it's been seen.
    Writer(
      "Packages/Start/Sources/StartDevice/PhoneStart.swift", 2,
      ["kept/messages.json", "shared/start.json"]),
    Writer("Packages/Messages/Sources/MessagesDevice/PhoneAlarms.swift", 1, ["alarms/alarms"]),
    Writer(
      "Packages/Messages/Sources/MessagesDevice/PhoneNotifications.swift", 1,
      ["notifications/message."]),
    // These two write for every `SavedStore`.
    Writer(ours + "SavedFiles/Disk.swift", 6, []),
    Writer(ours + "SavedFiles/SavedStore.swift", 1, []),
    Writer(
      ours + "SavedFiles/DeleteEverything.swift", 2,
      ["shared/erasing.json", "shared/erasing-ready.json"]),
    Writer(
      ours + "SavedFiles/AnswersFile.swift", 1, ["kept/setup.json", "kept/health.json"]),
    Writer(ours + "SavedFiles/NightsFile.swift", 1, ["kept/all-nights.json"]),
    Writer(ours + "SavedFiles/SettingsCopy.swift", 1, ["shared/settings.json"]),
    Writer(ours + "SavedFilesDevice/Keychain.swift", 1, ["keychain/phone.mark"]),
    Writer("Packages/Friends/Sources/FriendsDevice/FriendsFile.swift", 1, ["kept/friends.json"]),
    // These only clear.
    Writer(ours + "SavedFilesDevice/EarlierOnPhone.swift", 1, []),
    Writer(ours + "SavedFilesDevice/EraseOnPhone.swift", 3, []),
    Writer(
      "Packages/PostOffice/Sources/PostOfficeDevice/KeychainSafe.swift", 2, friends),
    Writer("Packages/Lock/Sources/LockDevice/SharedFolder.swift", 2, lockFiles),
    Writer("Packages/Lock/Sources/LockDevice/AppleScreenTime.swift", 4, lockWithiPhone),
    Writer(test + "PhoneTestDevice/Alarms.swift", 1, ["alarms/alarms"]),
    Writer(test + "PhoneTestDevice/Notes.swift", 1, ["notifications/phonetest"]),
    Writer(test + "PhoneTestDevice/Places.swift", 1, ["places/phonetest"]),
    // Copies a link for a test, and asks for alarms from the file above.
    Writer(test + "PhoneTestDevice/OpenButtons.swift", 3, []),
    Writer(
      test + "PhoneTestDevice/SetupChecks.swift", 2,
      ["iCloudKeychain/phone-test.sync", "timers/phonetest."]),
    Writer(
      test + "PhoneTestSharedDevice/Journal.swift", 4,
      [
        "shared/phone-test/entries.txt", "shared/phone-test/", "shared/phone-test-probe",
        "own/phone-test.txt",
      ]),
    Writer(
      "Monitor/PhoneTestWake.swift", 2, ["shared/phone-test/entries.txt", "shared/phone-test/"]),
  ]

  /// On the list before the code that writes it is here. Each wait ends by itself: the folder appears,
  /// or the words do, and from then on the test wants the writer above.
  struct Waiting {
    let until: Until
    let writes: Set<String>
    enum Until {
      case folder(String)
      case words(String)
      /// The name itself, typed by another part.
      case name(String)
    }
  }

  static let waiting = [
    Waiting(until: .name("window-gift."), writes: ["iCloudKeychain/window-gift."]),
    Waiting(until: .folder("Packages/PostOffice"), writes: friends),
    Waiting(
      until: .folder("Packages/PhoneTest"),
      writes: Set(Saved.phoneTest.map(\.id))),
  ]

  private static let friends = Set(Saved.friends.map(\.id)).subtracting(elsewhere)
  private static let lockFiles = Set(Saved.lock.filter(\.place.isFile).map(\.id))
  private static let lockWithiPhone = Set(Saved.lock.filter { !$0.place.isFile }.map(\.id))

  /// These name something that can write, and only look or take away. `FileManager` finds a folder, a
  /// delegate hears about a notification.
  static let readers: Set<String> = [
    "Monitor/DeviceActivityMonitorExtension.swift",
    test + "PhoneTestDevice/Health.swift", test + "PhoneTestSharedDevice/Phone.swift",
    ours + "SavedFiles/EarlierFolder.swift", ours + "SavedFiles/Folders.swift",
    ours + "SavedFilesDevice/Folders+Phone.swift",
    "Packages/Start/Sources/StartDevice/PhoneAsking.swift",
    features + "App/AppDelegate.swift",
  ]

  /// Not on the phone at all: the post office's server keeps it, and no code here writes it.
  static let elsewhere: Set<String> = ["server/box"]

  /// Names that look like a file's and aren't one the app writes: what's shipped inside it, and the
  /// end of a file that isn't whole yet.
  static let shipped: Set<String> = [".new"]

  /// Typed in a call that writes, and not a name of what's written.
  static let otherWords: Set<String> = ["Copied."]

  private static let features = "Packages/TollFeatures/Sources/TollFeatures/"
  private static let ours = "Packages/SavedFiles/Sources/"
  private static let test = "Packages/PhoneTest/Sources/"
}
