// swift-tools-version: 6.0
import PackageDescription

// The running app: its parts put together, its start and its pages. AppRoot opens it.
let package = Package(
  name: "RunningApp",
  platforms: [.iOS("26.5")],
  products: [.library(name: "RunningApp", targets: ["RunningApp"])],
  dependencies: [
    .package(path: "../Alarm"),
    .package(path: "../Diary"),
    .package(path: "../Look"),
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
    .package(path: "../Screens"),
    .package(path: "../Shop"),
    .package(path: "../SleepRecord"),
    .package(path: "../Stage"),
    .package(path: "../Start"),
    .package(path: "../Voice"),
    .package(path: "../Widgets"),
    .package(path: "../Windows"),
  ],
  targets: [
    .target(
      name: "RunningApp",
      dependencies: [
        .product(name: "Alarm", package: "Alarm"),
        .product(name: "AlarmDevice", package: "Alarm"),
        .product(name: "Diary", package: "Diary"),
        .product(name: "Look", package: "Look"),
        .product(name: "Words", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "SavedFilesDevice", package: "SavedFiles"),
        .product(name: "AllPages", package: "Screens"),
        .product(name: "CantSleepPages", package: "Screens"),
        .product(name: "SetupPages", package: "Screens"),
        .product(name: "ShopRules", package: "Shop"),
        .product(name: "SleepRecordDevice", package: "SleepRecord"),
        .product(name: "Stage", package: "Stage"),
        .product(name: "StageRules", package: "Stage"),
        .product(name: "Start", package: "Start"),
        .product(name: "StartDevice", package: "Start"),
        .product(name: "StartKeepers", package: "Start"),
        .product(name: "Voice", package: "Voice"),
        .product(name: "VoiceDevice", package: "Voice"),
        .product(name: "WidgetRules", package: "Widgets"),
        .product(name: "WidgetViews", package: "Widgets"),
        .product(name: "WidgetsDevice", package: "Widgets"),
        .product(name: "WindowDrawing", package: "Windows"),
        .product(name: "WindowEngine", package: "Windows"),
        .product(name: "WindowsOnPhone", package: "Windows"),
      ])
  ]
)
