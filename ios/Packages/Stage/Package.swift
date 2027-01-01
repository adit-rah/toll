// swift-tools-version: 6.0
import PackageDescription

// The one stage that draws every page. `StageRules` decides and builds anywhere, so it's tested on
// Linux. `Stage` only draws, behind `#if canImport(SwiftUI)`.
let package = Package(
  name: "Stage",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "StageRules", targets: ["StageRules"]),
    .library(name: "Stage", targets: ["Stage"]),
  ],
  dependencies: [
    .package(path: "../Look"),
    .package(path: "../Promises"),
    // For the tests only: the windows say their own colors.
    .package(path: "../Windows"),
  ],
  targets: [
    .target(
      name: "StageRules",
      dependencies: [
        .product(name: "Look", package: "Look"),
        .product(name: "Words", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
      ]),
    .target(
      name: "Stage",
      dependencies: [
        "StageRules",
        .product(name: "Look", package: "Look"),
        .product(name: "Words", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
      ]),
    .testTarget(
      name: "StageRulesTests",
      dependencies: [
        "StageRules",
        .product(name: "Words", package: "Look"),
        .product(name: "Look", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "WindowEngine", package: "Windows"),
      ]),
    // On a Mac only: they draw.
    .testTarget(
      name: "StageTests",
      dependencies: [
        "Stage", "StageRules",
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ]),
  ]
)
