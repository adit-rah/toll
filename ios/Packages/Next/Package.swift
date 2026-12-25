// swift-tools-version: 6.0
import PackageDescription

// The app, put together from its parts. TollFeatures opens it. A part joins by adding its package
// here.
let package = Package(
  name: "Next",
  platforms: [.iOS("26.5")],
  products: [.library(name: "Next", targets: ["Next"])],
  dependencies: [
    .package(path: "../Dictation"),
    .package(path: "../Evening"),
    .package(path: "../Alarm"),
    .package(path: "../Friends"),
    .package(path: "../Look"),
    .package(path: "../PhoneTest"),
    .package(path: "../PlanEngine"),
    .package(path: "../Promises"),
    .package(path: "../Screens"),
    .package(path: "../TryPages"),
    .package(path: "../Stage"),
    .package(path: "../SavedFiles"),
    .package(path: "../SleepRecord"),
    .package(path: "../Start"),
    .package(path: "../Windows"),
    .package(path: "../Messages"),
    .package(path: "../PostOffice"),
    .package(path: "../Widgets"),
  ],
  targets: [
    .target(
      name: "Next",
      dependencies: [
        // Not used yet: here so both are built for iPhone.
        .product(name: "Dictation", package: "Dictation"),
        .product(name: "EveningDevice", package: "Evening"),
        .product(name: "AlarmDevice", package: "Alarm"),
        .product(name: "Friends", package: "Friends"),
        .product(name: "FriendsDevice", package: "Friends"),
        .product(name: "Look", package: "Look"),
        .product(name: "Words", package: "Look"),
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "PlanEngineDevice", package: "PlanEngine"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "Start", package: "Start"),
        .product(name: "StartDevice", package: "Start"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "AllPages", package: "Screens"),
        .product(name: "TryPages", package: "TryPages"),
        .product(name: "Stage", package: "Stage"),
        .product(name: "StageRules", package: "Stage"),
        .product(name: "PhoneTestDevice", package: "PhoneTest"),
        .product(name: "PostOffice", package: "PostOffice"),
        .product(name: "PostOfficeDevice", package: "PostOffice"),
        .product(name: "Sealing", package: "PostOffice"),
        .product(name: "EarlierFiles", package: "SavedFiles"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "SavedFilesDevice", package: "SavedFiles"),
        .product(name: "WindowDrawing", package: "Windows"),
        .product(name: "WindowEngine", package: "Windows"),
        .product(name: "Messages", package: "Messages"),
        .product(name: "MessagesDevice", package: "Messages"),
        .product(name: "WidgetRules", package: "Widgets"),
        .product(name: "WidgetViews", package: "Widgets"),
        .product(name: "WidgetsDevice", package: "Widgets"),
        "NextDevice",
        .product(name: "SleepRecord", package: "SleepRecord"),
        .product(name: "SleepRecordDevice", package: "SleepRecord"),
      ]),
    // What a render needs of iPhone: a file it's told by, and a log line.
    .target(name: "NextDevice"),
  ]
)
