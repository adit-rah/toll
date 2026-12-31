// swift-tools-version: 6.0
import PackageDescription

// What the widgets show, and what their buttons send. WidgetRules is pure: it's given the time and
// what the lock and the app left. WidgetViews draws a card, and WidgetsDevice reads the files and
// talks to iPhone. The extension loads these and no lock.
let package = Package(
  name: "Widgets",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "WidgetRules", targets: ["WidgetRules"]),
    .library(name: "WidgetViews", targets: ["WidgetViews"]),
    .library(name: "WidgetsDevice", targets: ["WidgetsDevice"]),
  ],
  dependencies: [
    .package(path: "../Look"),
    .package(path: "../Messages"),
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
    .package(path: "../Windows"),
  ],
  targets: [
    .target(
      name: "WidgetRules",
      dependencies: [
        .product(name: "Messages", package: "Messages"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "Words", package: "Look"),
      ]),
    .target(
      name: "WidgetViews",
      dependencies: [
        "WidgetRules",
        .product(name: "Look", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "WindowDrawing", package: "Windows"),
        .product(name: "WindowEngine", package: "Windows"),
      ]),
    .target(
      name: "WidgetsDevice",
      dependencies: [
        "WidgetRules",
        "WidgetViews",
        .product(name: "Messages", package: "Messages"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "SavedFilesDevice", package: "SavedFiles"),
        .product(name: "Words", package: "Look"),
      ]),
    .testTarget(
      name: "WidgetRulesTests",
      dependencies: [
        "WidgetRules",
        .product(name: "Messages", package: "Messages"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "Look", package: "Look"),
        .product(name: "WindowEngine", package: "Windows"),
      ]),
  ]
)
