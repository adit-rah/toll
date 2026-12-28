@testable import SavedFiles

/// All code that writes something down, and what. When a test sends you here: say what the new code
/// writes, how long it's kept, whether it's in a backup and whether it's about health in `SavedList`,
/// then add the file here with the number of writes it makes.
/// A new part's writers go in a file of its own beside this one, `Writers+Plan.swift`:
/// `extension Writer { static let planWriters: [Writer] = […] }`.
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

  static let all: [Writer] =
    parts + found + [
      // A helper for the lines below it: the names are the callers'.
      Writer(lock + "Files/AppGroup.swift", 4, []),
      Writer(
        lock + "Files/StateFile.swift", 1,
        ["shared/state.v", "shared/state.partial-", "shared/state.unreadable-"]),
      Writer(lock + "Files/TransitionLog.swift", 4, ["shared/transitions.jsonl"]),
      Writer(lock + "Nights/NightKeeper.swift", 1, ["shared/transitions.jsonl"]),
      Writer(core + "TollScreenTime/Coordinator+Live.swift", 1, ["shared/transitions.jsonl"]),
      Writer(lock + "Files/WindowsFile.swift", 3, ["shared/windows.json"]),
      Writer(lock + "Nights/NightLog.swift", 2, ["shared/nights.jsonl"]),
      Writer(
        "Packages/Lock/Sources/LockOnPhone/ScheduleAdapter.swift", 4,
        ["timers/w.", "timers/s.", "timers/t.", "timers/door", "timers/hold"]),
      Writer(
        "Packages/Lock/Sources/LockOnPhone/ShieldAdapter.swift", 2,
        Set((0..<8).map { "shields/block.\($0)" } + ["shields/sleep"])),
      Writer(core + "TollCore/Persist/DuskStore.swift", 2, ["shared/state.json"]),
      Writer(core + "TollCore/Persist/EndedLock.swift", 3, ["shared/old-lock-ended"]),
      Writer(core + "TollCore/Persist/HealthCorrection.swift", 1, ["shared/nights.jsonl"]),
      Writer(core + "TollCore/Persist/LedgerReadBack.swift", 2, ["shared/ledger-readback.txt"]),
      Writer(core + "TollCore/Persist/ModelFile.swift", 1, ["shared/model.json"]),
      Writer(core + "TollCore/Persist/NightLedger+Log.swift", 1, ["shared/nights.jsonl"]),
      Writer(core + "TollCore/Persist/SetupDraftFile.swift", 1, ["own/setup-draft.json"]),
      Writer(core + "TollCore/Persist/StoreLog.swift", 2, ["shared/store.jsonl"]),
      Writer(
        core + "TollScreenTime/HeadsUpNotifications.swift", 1,
        ["notifications/headsUp-", "notifications/dawn-", "notifications/skips-"]),
      // These only clear.
      Writer(core + "TollScreenTime/OldShields.swift", 1, []),
      Writer(core + "TollScreenTime/TollLeftovers.swift", 2, []),
      Writer(data + "Keychain/Keychain.swift", 2, []),
      Writer(
        data + "Keychain/NightLedgerStore.swift", 7,
        [
          "keychain/nights.", "iCloudKeychain/nights.", "keychain/nights.keep",
          "iCloudKeychain/nights.keep",
        ]),
      Writer(data + "Location/LocationAccess.swift", 1, ["choices/askedAlways"]),
      Writer(data + "Location/PlaceMonitor.swift", 1, ["places/places"]),
      Writer(data + "Model/ModelStore.swift", 1, ["shared/model.json"]),
      Writer(
        data + "Purchase/StoreRefresh.swift", 1, ["tasks/com.advan.toll.store-refresh"]),
      Writer(
        data + "Purchase/TrialClock.swift", 1,
        ["keychain/trialStart", "iCloudKeychain/trialStart"]),
      Writer(
        features + "Insights/SkyHeader.swift", 1,
        ["choices/dusk.sky.seen"]),
      Writer(
        features + "Settings/SettingsView.swift", 1,
        ["choices/appearance"]),
    ]

  private static let parts = [
    Writer(
      "Packages/Shop/Sources/ShopStore/CloudKeychain.swift", 2,
      ["iCloudKeychain/window-gift.", "iCloudKeychain/window-nights"]),
    Writer("Packages/Start/Sources/StartKeepers/Parts/ShopKeeper.swift", 1, ["kept/view.json"]),
    Writer("Packages/PlanEngine/Sources/PlanEngineDevice/PlanFile.swift", 2, ["kept/plan.json"]),
    Writer("Packages/Evening/Sources/Evening/Evening.swift", 1, ["kept/evening.json"]),
    // A reminder they asked for is theirs from then on, in the Reminders app.
    Writer("Packages/Evening/Sources/EveningDevice/PhoneReminders.swift", 2, []),
    Writer("Packages/Alarm/Sources/AlarmDevice/PhoneAlarms.swift", 1, ["alarms/alarms"]),
    // Keeps what `Messenger` says was said, and that something was lost until it's been seen.
    Writer(
      "Packages/Start/Sources/StartDevice/PhoneStart.swift", 2,
      ["kept/messages.json", "shared/start.json"]),
    Writer(
      "Packages/Start/Sources/StartDevice/GatedPlan.swift", 1, ["kept/plan.json"]),
    Writer("Packages/Start/Sources/StartDevice/TroubleDesk.swift", 1, ["kept/told.json"]),
    // Only the same files again, in today's shape.
    Writer("Packages/Start/Sources/StartDevice/PhoneUpkeep.swift", 2, []),
    Writer("Packages/TheDay/Sources/TheDayDevice/PhoneDay.swift", 1, ["alarms/alarms"]),
    Writer(
      "Packages/Messages/Sources/MessagesDevice/PhoneNotifications.swift", 1,
      ["notifications/message."]),
    Writer("Packages/Trouble/Sources/OpeningOnPhone/NoteFile.swift", 3, ["own/opening"]),
    // Hands iPhone the widget to draw ahead. It writes no file.
    Writer(
      "Packages/Widgets/Sources/WidgetsDevice/EveningWidget.swift", 1, ["widget/evening"]),
    Writer("Packages/Start/Sources/StartDevice/BackgroundWake.swift", 1, ["tasks/app.refresh"]),
    Writer(
      "Packages/Widgets/Sources/WidgetsDevice/FriendsWidget.swift", 1, ["widget/friends"]),
    Writer(
      "Packages/Start/Sources/StartKeepers/Parts/WidgetDayKeeper.swift", 1,
      ["kept/widget-day.json"]),
    // Opens files for everyone, and keeps beside each what couldn't be saved in it.
    Writer(
      "Packages/Trouble/Sources/Keeping/KeptFiles.swift", 8,
      Set(Saved.all.compactMap(\.waiting?.id))),
    // Hands iPhone the widget to draw ahead. It writes no file.
    Writer(
      "Packages/Widgets/Sources/WidgetsDevice/EveningWidget.swift", 1, ["widget/evening"]),
    // These three write for every `SavedStore`.
    Writer(ours + "SavedFiles/Filing.swift", 1, []),
    Writer(ours + "SavedFiles/Disk.swift", 7, []),
    Writer(ours + "SavedFiles/SavedStore.swift", 1, []),
    // One of the three only looks.
    Writer(
      ours + "SavedFiles/DeleteEverything.swift", 3,
      ["shared/erasing.json", "shared/erasing-ready.json"]),
    Writer(
      ours + "SavedFiles/AnswersFile.swift", 1,
      [
        "kept/setup.json", "kept/health.json", "kept/night.json", "kept/sunday.json",
        "kept/leaving.json", "kept/kept-times.json", "kept/trials.json", "kept/day.json",
        "kept/calendar.json", "kept/view.json",
        "kept/zone-said.json", "kept/choices.json", "kept/alarm.json", "kept/bad-night.json",
      ]),
    Writer(ours + "SavedFiles/Jobs/Upkeep.swift", 1, ["kept/upkeep.json"]),
    Writer(
      "Packages/SleepRecord/Sources/SleepRecordDevice/ZoneFile.swift", 1, ["kept/zones.json"]),
    Writer(ours + "SavedFiles/NightsFile.swift", 1, ["kept/all-nights.json"]),
    Writer(ours + "SavedFiles/SettingsCopy.swift", 1, ["shared/settings.json"]),
    Writer(ours + "SavedFilesDevice/Keychain.swift", 1, ["keychain/phone.mark"]),
    Writer("Packages/Friends/Sources/FriendsDevice/FriendsFile.swift", 1, ["kept/friends.json"]),
    Writer(
      "Packages/Friends/Sources/FriendsDevice/FriendsWidgetFile.swift", 1,
      ["kept/friends-widget.json"]),
    // These only clear.
    Writer("Packages/Start/Sources/StartDevice/PhonePlaces.swift", 1, ["places/home"]),
    Writer(ours + "SavedFilesDevice/EarlierOnPhone.swift", 1, []),
    Writer(ours + "SavedFilesDevice/EraseOnPhone.swift", 3, []),
    Writer(
      "Packages/PostOffice/Sources/PostOfficeDevice/KeychainSafe.swift", 2, friends),
    Writer("Packages/Lock/Sources/LockDevice/SharedFolder.swift", 3, lockFiles),
    Writer("Packages/Lock/Sources/LockDevice/AppleScreenTime.swift", 4, lockWithiPhone),
    Writer(test + "PhoneTestDevice/Alarms.swift", 1, ["alarms/alarms"]),
    Writer(test + "PhoneTestDevice/Notes.swift", 1, ["notifications/phonetest"]),
    // Keeps which start of the phone it last saw, through the journal.
    Writer(test + "PhoneTestDevice/Reading.swift", 1, []),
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
    "Packages/Lock/Sources/LockOnPhone/Names.swift",
    test + "PhoneTestDevice/Health.swift", test + "PhoneTestSharedDevice/Phone.swift",
    // Ask iPhone which timers and shields there are.
    test + "PhoneTestDevice/RealTests.swift",
    ours + "SavedFiles/EarlierFolder.swift", ours + "SavedFiles/Folders.swift",
    ours + "SavedFiles/Folders+Sizes.swift",
    ours + "SavedFiles/Jobs/EarlierGone.swift", ours + "SavedFiles/Jobs/Leftovers.swift",
    // Puts two values together, and hands the result back.
    ours + "SavedFiles/Added.swift",
    // These write through each file's own store, which has a line above.
    ours + "SavedFiles/Jobs/TodaysShape.swift",
    "Packages/Trouble/Sources/Keeping/KeptState.swift",
    "Packages/Trouble/Sources/Keeping/KeptStore.swift",
    "Packages/Trouble/Sources/Keeping/Waiting.swift",
    ours + "SavedFilesDevice/Folders+Phone.swift",
    // Holds the disk for the parts that write.
    "Packages/Start/Sources/StartDevice/Gate.swift",
    "Packages/Next/Sources/Next/AppParts.swift",
    // Keeps only through `AnswersFile`, which is in the table.
    "Packages/Start/Sources/StartKeepers/MadePart.swift",
    "Packages/Start/Sources/StartKeepers/NightChoices.swift",
    "Packages/Start/Sources/StartKeepers/SetupKeeper.swift",
    // Reads which scene a render wants next.
    "Packages/Next/Sources/NextDevice/RenderWalk.swift",
    "Packages/Start/Sources/StartDevice/PhoneAsking.swift",
    // Hears taps on notifications. The one that posts them is in the table.
    "Packages/Start/Sources/StartDevice/NotificationTaps.swift",
    // Stops the alarm that's ringing, and sets none.
    "Packages/Alarm/Sources/AlarmDevice/AlarmStopped.swift",
    // Asks Apple Health to read, and writes nothing.
    "Packages/SleepRecord/Sources/SleepRecordDevice/PhoneSleep.swift",
    // Reads when events start and end, and changes none.
    "Packages/TheDay/Sources/TheDayDevice/PhoneCalendar.swift",
    data + "Health/SleepSource.swift", data + "Model/ModelStore+Insight.swift",
    data + "Notifications/NotificationAdapter.swift", data + "Notifications/NotificationTaps.swift",
    features + "App/Launch.swift",
    features + "App/AppModel+Upgrades.swift",
    features + "App/OldLock.swift", features + "Demo/DemoNight.swift",
    features + "Demo/DemoPolish.swift", features + "Demo/DemoScenario.swift",
  ]

  /// Not on the phone at all: the post office's server keeps it, and no code here writes it.
  static let elsewhere: Set<String> = ["server/box"]

  /// Names that look like a file's and aren't one the app writes: what's shipped inside it, and the
  /// end of a file that isn't whole yet.
  static let shipped: Set<String> = [".new"]

  /// Typed in a call that writes, and not a name of what's written.
  static let otherWords: Set<String> = ["Copied."]

  static let lock = "Packages/Lock/Sources/Lock/"
  static let core = "Packages/TollCore/Sources/"
  static let data = "Packages/TollData/Sources/TollData/"
  static let features = "Packages/TollFeatures/Sources/TollFeatures/"
  static let ours = "Packages/SavedFiles/Sources/"
  static let test = "Packages/PhoneTest/Sources/"
}
