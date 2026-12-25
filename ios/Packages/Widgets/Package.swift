// swift-tools-version: 6.0
import PackageDescription

// What the widgets show, and what their buttons send. The rules are pure: they're given the time,
// what the lock left for them and the parts that make words. The extension loads this and no lock.
let package = Package(
  name: "Widgets",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "WidgetRules", targets: ["WidgetRules"])],
  dependencies: [
    .package(path: "../Promises"),
    .package(path: "../Messages"),
  ],
  targets: [
    .target(
      name: "WidgetRules",
      dependencies: [
        .product(name: "Messages", package: "Messages"),
        .product(name: "Promises", package: "Promises"),
      ]),
    .testTarget(
      name: "WidgetRulesTests",
      dependencies: [
        "WidgetRules",
        .product(name: "Messages", package: "Messages"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ]),
  ]
)
