import EarlierFiles
import Foundation
import Testing

/// What someone who updates may still have on their iPhone, or is asked, by name. The names are
/// typed out here as they were released: one that changes in the code must fail.
struct UpdatedAppTests {
  private static let ios = (0..<5).reduce(URL(filePath: #filePath)) { url, _ in
    url.deletingLastPathComponent()
  }

  private static func text(_ path: String) throws -> String {
    try String(contentsOf: ios.appending(path: path), encoding: .utf8)
  }

  private static let swift: String = {
    var all = ""
    let files = FileManager.default.enumerator(at: ios, includingPropertiesForKeys: nil)
    while let file = files?.nextObject() as? URL {
      let path = file.path
      if file.pathExtension == "swift", !path.contains("/.build/"), !path.contains("/Tests/") {
        all += (try? String(contentsOf: file, encoding: .utf8)) ?? ""
      }
    }
    return all
  }()

  @Test func theEarlierAppsNamesStandAsItWroteThem() {
    #expect(EarlierNames.reminders == ["headsUp-", "dawn-", "skips-"])
    #expect(EarlierNames.task == "com.advan.toll.store-refresh")
    #expect(EarlierNames.places == "places")
    #expect(EarlierNames.shields == (0..<8).map { "block.\($0)" } + ["sleep", "blocks"])
    #expect(EarlierNames.timers == ["w.", "s.", "t.", "door", "hold", "sleep."])
    #expect(EarlierNames.state == "state.json")
    #expect(EarlierNames.windows == "windows.json" && EarlierNames.nights == "nights.jsonl")
  }

  @Test func itsRemindersAndWakeAreTakenDown() throws {
    let code = try Self.text("Packages/SavedFiles/Sources/SavedFilesDevice/EarlierOnPhone.swift")
    for call in [
      "cancel(taskRequestWithIdentifier: EarlierNames.task)", "removePendingNotificationRequests",
      "removeDeliveredNotifications",
    ] {
      #expect(code.contains(call), "\(call)")
    }
    #expect(
      try Self.text("Packages/Start/Sources/StartDevice/PhoneStart.swift")
        .contains("EarlierOnPhone.takeDownTheRest()"))
  }

  /// A button on a widget, a control, an alarm or a Shortcut calls its intent by the type's name.
  @Test(arguments: [
    "AlarmStopped", "BedIntent", "CantSleepIntent", "ControlLockIntent", "FriendsChoiceIntent",
    "ImUp", "LockNowIntent", "StopTestAlarm", "TapIntent",
  ])
  func aReleasedIntentKeepsItsName(_ name: String) {
    #expect(Self.swift.contains("public struct \(name): "), "\(name)")
  }

  /// A widget that's been placed is found by its kind.
  @Test(arguments: ["cant-sleep", "evening", "friends", "lock-now"])
  func aReleasedWidgetKeepsItsKind(_ kind: String) {
    #expect(
      Self.swift.contains("Configuration(kind: \"\(kind)\"")
        || Self.swift.contains("kind: \"\(kind)\","))
  }

  @Test func theWakeIsAskedForUnderTheNameTheAppListens() throws {
    for file in [
      "Config/App-Info.plist", "App/TollApp.swift",
      "Packages/Start/Sources/StartDevice/BackgroundWake.swift",
    ] {
      #expect(try Self.text(file).contains("app.refresh"), "\(file)")
    }
  }

  /// Every permission the code asks iPhone for has its sentence.
  @Test(arguments: [
    ("requestWhenInUseAuthorization", "NSLocationWhenInUseUsageDescription"),
    ("requestAlwaysAuthorization", "NSLocationAlwaysAndWhenInUseUsageDescription"),
    ("requestFullAccessToEvents", "NSCalendarsFullAccessUsageDescription"),
    ("requestFullAccessToReminders", "NSRemindersFullAccessUsageDescription"),
    ("requestRecordPermission", "NSMicrophoneUsageDescription"),
    ("SFSpeechRecognizer.requestAuthorization", "NSSpeechRecognitionUsageDescription"),
    ("AlarmManager.shared.requestAuthorization", "NSAlarmKitUsageDescription"),
    ("HKHealthStore", "NSHealthShareUsageDescription"),
  ])
  func whatIsAskedIsExplained(_ call: String, _ key: String) throws {
    #expect(Self.swift.contains(call), "\(call) is gone: take \(key) out")
    #expect(try Self.text("Config/App-Info.plist").contains("<key>\(key)</key>"))
  }

  @Test(arguments: ["App", "Widgets"])
  func readingAFilesDateIsDeclared(_ target: String) throws {
    #expect(Self.swift.contains("[.modificationDate]"))
    #expect(
      try Self.text("\(target)/PrivacyInfo.xcprivacy")
        .contains("NSPrivacyAccessedAPICategoryFileTimestamp"))
  }
}
