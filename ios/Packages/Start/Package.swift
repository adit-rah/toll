// swift-tools-version: 6.0
import PackageDescription

// What happens as the app opens, in order, and the one set of parts its screens are given. Only the
// app loads it: an extension starts the lock and nothing else.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")
let earlier = Target.Dependency.product(name: "EarlierFiles", package: "SavedFiles")
let saved = Target.Dependency.product(name: "SavedFiles", package: "SavedFiles")

let package = Package(
  name: "Start",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Start", targets: ["Start"]),
    .library(name: "StartKeepers", targets: ["StartKeepers"]),
    .library(name: "StartDevice", targets: ["StartDevice"]),
  ],
  dependencies: [
    .package(path: "../Alarm"),
    .package(path: "../CalendarDays"),
    .package(path: "../Dictation"),
    .package(path: "../Evening"),
    .package(path: "../Lock"),
    .package(path: "../Look"),
    .package(path: "../Messages"),
    .package(path: "../PlanEngine"),
    .package(path: "../Promises"),
    .package(path: "../Proof"),
    .package(path: "../SavedFiles"),
    .package(path: "../Trouble"),
    .package(path: "../Friends"),
    .package(path: "../Guess"),
    .package(path: "../PostOffice"),
    .package(path: "../Screens"),
    .package(path: "../SleepRecord"),
    .package(path: "../TheDay"),
    .package(path: "../Trials"),
    .package(path: "../Voice"),
    // For a test: a report's steps, walked again on a made-up iPhone. The app gets it from Next alone.
    .package(path: "../Diary"),
    // For a test: what the widget would say from the files the app and the lock leave.
    .package(path: "../Widgets"),
  ],
  targets: [
    // The order, and what each failure turns off. It touches nothing itself.
    .target(
      name: "Start",
      dependencies: [
        promises, earlier, saved, .product(name: "SleepRecord", package: "SleepRecord"),
      ]),
    // What does and keeps things for the features' own pages.
    .target(
      name: "StartKeepers",
      dependencies: [
        "Start", promises, saved, .product(name: "Alarm", package: "Alarm"),
        .product(name: "Dictation", package: "Dictation"),
        .product(name: "Evening", package: "Evening"),
        .product(name: "EveningDevice", package: "Evening"),
        .product(name: "Guess", package: "Guess"),
        .product(name: "BadNightPages", package: "Screens"),
        .product(name: "CantSleepPages", package: "Screens"),
        .product(name: "FriendsPages", package: "Screens"),
        .product(name: "EarlyStartsPages", package: "Screens"),
        .product(name: "CalendarDays", package: "CalendarDays"),
        .product(name: "HealthPages", package: "Screens"),
        .product(name: "LifeChangesPages", package: "Screens"),
        .product(name: "LockSettingsPages", package: "Screens"),
        .product(name: "PlanPages", package: "Screens"),
        .product(name: "QuestionPages", package: "Screens"),
        .product(name: "SundayPages", package: "Screens"),
        .product(name: "TravelPages", package: "Screens"),
        .product(name: "SettingsPages", package: "Screens"),
        .product(name: "SetupPages", package: "Screens"),
        .product(name: "DayPages", package: "Screens"),
        .product(name: "TheDay", package: "TheDay"),
        .product(name: "TheDayDevice", package: "TheDay"),
        .product(name: "Trials", package: "Trials"),
        .product(name: "TellUsPages", package: "Screens"),
        .product(name: "Voice", package: "Voice"),
        .product(name: "Words", package: "Look"),
      ]),
    // The real parts, and the list of what still stands in for one.
    .target(
      name: "StartDevice",
      dependencies: [
        "Start", promises, earlier, saved,
        .product(name: "StandIns", package: "Promises"),
        .product(name: "SavedFilesDevice", package: "SavedFiles"),
        .product(name: "FriendsDevice", package: "Friends"),
        .product(name: "OpeningOnPhone", package: "Trouble"),
        .product(name: "Keeping", package: "Trouble"),
        .product(name: "Trouble", package: "Trouble"),
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "PlanEngineDevice", package: "PlanEngine"),
        .product(name: "Messages", package: "Messages"),
        .product(name: "MessagesDevice", package: "Messages"),
        .product(name: "Friends", package: "Friends"),
        .product(name: "FriendsDevice", package: "Friends"),
        .product(name: "PostOffice", package: "PostOffice"),
        .product(name: "PostOfficeDevice", package: "PostOffice"),
      ]),
    .testTarget(
      name: "StartTests",
      dependencies: [
        "Start", "StartDevice", "StartKeepers", promises, earlier, saved,
        .product(name: "Alarm", package: "Alarm"),
        .product(name: "BadNightPages", package: "Screens"),
        .product(name: "Diary", package: "Diary"),
        .product(name: "Guess", package: "Guess"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "AllPages", package: "Screens"),
        .product(name: "CantSleepPages", package: "Screens"),
        .product(name: "HealthPages", package: "Screens"),
        .product(name: "SettingsPages", package: "Screens"),
        .product(name: "SetupPages", package: "Screens"),
        .product(name: "TheDay", package: "TheDay"),
        .product(name: "Trials", package: "Trials"),
        .product(name: "TellUsPages", package: "Screens"),
        .product(name: "TravelPages", package: "Screens"),
        .product(name: "Proof", package: "Proof"),
        .product(name: "SleepRecord", package: "SleepRecord"),
        .product(name: "Voice", package: "Voice"),
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "PlanEngineDevice", package: "PlanEngine"),
        .product(name: "LockRules", package: "Lock"),
        .product(name: "LockDevice", package: "Lock"),
        .product(name: "Messages", package: "Messages"),
      ]),
    // Friends over the app's own host, with a made-up server.
    .testTarget(
      name: "WithFriendsTests",
      dependencies: [
        "Start", "StartDevice", "StartKeepers", promises, earlier, saved,
        .product(name: "StandIns", package: "Promises"),
        .product(name: "Keeping", package: "Trouble"),
        .product(name: "FriendsPages", package: "Screens"),
        .product(name: "InvitePages", package: "Screens"),
        .product(name: "Messages", package: "Messages"),
        .product(name: "PostOffice", package: "PostOffice"),
        .product(name: "Sealing", package: "PostOffice"),
        .product(name: "WidgetRules", package: "Widgets"),
      ]),
    // Nothing that's kept is lost by reading it back.
    .testTarget(
      name: "KeptTests",
      dependencies: [
        "Start", "StartDevice", "StartKeepers", promises, saved,
        .product(name: "Alarm", package: "Alarm"),
        .product(name: "BadNightPages", package: "Screens"),
        .product(name: "CantSleepPages", package: "Screens"),
        .product(name: "Evening", package: "Evening"),
        .product(name: "Guess", package: "Guess"),
        .product(name: "Keeping", package: "Trouble"),
        .product(name: "Trouble", package: "Trouble"),
        .product(name: "Friends", package: "Friends"),
        .product(name: "HealthPages", package: "Screens"),
        .product(name: "LockDevice", package: "Lock"),
        .product(name: "LockRules", package: "Lock"),
        .product(name: "Messages", package: "Messages"),
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "PostOffice", package: "PostOffice"),
        .product(name: "QuestionPages", package: "Screens"),
        .product(name: "Sealing", package: "PostOffice"),
        .product(name: "SettingsPages", package: "Screens"),
        .product(name: "SetupPages", package: "Screens"),
        .product(name: "SundayPages", package: "Screens"),
        .product(name: "TravelPages", package: "Screens"),
        .product(name: "TheDay", package: "TheDay"),
        .product(name: "Trials", package: "Trials"),
        .product(name: "Voice", package: "Voice"),
      ]),
  ]
)
