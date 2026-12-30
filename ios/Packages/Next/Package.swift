// swift-tools-version: 6.0
import PackageDescription

// What can be tried and isn't the app: the developers' page, the pictures a render asks for and the
// phone test. A store build is refused while the app loads it.
let package = Package(
  name: "Next",
  platforms: [.iOS("26.5")],
  products: [.library(name: "Next", targets: ["Next"])],
  dependencies: [
    .package(path: "../Guess"),
    .package(path: "../Look"),
    .package(path: "../PhoneTest"),
    .package(path: "../Promises"),
    .package(path: "../RunningApp"),
    .package(path: "../Screens"),
    .package(path: "../TryPages"),
    .package(path: "../Stage"),
    .package(path: "../SavedFiles"),
    .package(path: "../Start"),
    .package(path: "../Windows"),
    .package(path: "../Messages"),
    .package(path: "../Widgets"),
  ],
  targets: [
    .target(
      name: "Next",
      dependencies: [
        .product(name: "Guess", package: "Guess"),
        .product(name: "Look", package: "Look"),
        .product(name: "Words", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "RunningApp", package: "RunningApp"),
        .product(name: "Start", package: "Start"),
        .product(name: "StartDevice", package: "Start"),
        .product(name: "StartKeepers", package: "Start"),
        .product(name: "SetupPages", package: "Screens"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "AllPages", package: "Screens"),
        .product(name: "TryPages", package: "TryPages"),
        .product(name: "Stage", package: "Stage"),
        .product(name: "StageRules", package: "Stage"),
        .product(name: "PhoneTestDevice", package: "PhoneTest"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "SavedFilesDevice", package: "SavedFiles"),
        .product(name: "WindowDrawing", package: "Windows"),
        .product(name: "WindowEngine", package: "Windows"),
        .product(name: "Messages", package: "Messages"),
        .product(name: "WidgetRules", package: "Widgets"),
        .product(name: "WidgetViews", package: "Widgets"),
        "NextDevice",
      ]),
    // What a render needs of iPhone: a file it's told by, and a log line.
    .target(name: "NextDevice"),
  ]
)
