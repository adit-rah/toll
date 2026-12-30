// swift-tools-version: 6.0
import PackageDescription

// What the app does when something goes wrong. Only the app loads it.
let package = Package(
  name: "Trouble",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Opening", targets: ["Opening"]),
    .library(name: "OpeningOnPhone", targets: ["OpeningOnPhone"]),
    .library(name: "Trouble", targets: ["Trouble"]),
    .library(name: "Keeping", targets: ["Keeping"]),
    .library(name: "PlainPages", targets: ["PlainPages"]),
  ],
  dependencies: [
    .package(path: "../Look"),
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
    .package(path: "../Stage"),
  ],
  targets: [
    // Whether the last openings got anywhere. It runs before everything else, so it loads nothing.
    .target(name: "Opening"),
    // The note's file, and who is opening the app.
    .target(name: "OpeningOnPhone", dependencies: ["Opening"]),
    // What the bare page does, and what it may say about this iPhone.
    .target(
      name: "Trouble",
      dependencies: ["Opening", .product(name: "Promises", package: "Promises")]),
    // What couldn't be saved is kept, and saved later.
    .target(name: "Keeping", dependencies: [.product(name: "SavedFiles", package: "SavedFiles")]),
    // Draws a page with iPhone's own parts and nothing of the app's look.
    .target(
      name: "PlainPages",
      dependencies: [
        "Trouble",
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "StageRules", package: "Stage"),
        .product(name: "Words", package: "Look"),
      ]),
    .testTarget(name: "OpeningTests", dependencies: ["Opening", "OpeningOnPhone"]),
    .testTarget(
      name: "KeepingTests",
      dependencies: [
        "Keeping", .product(name: "Promises", package: "Promises"),
        .product(name: "SavedFiles", package: "SavedFiles"),
      ]),
    .testTarget(
      name: "TroubleTests",
      dependencies: [
        "Trouble", "Opening", "PlainPages",
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "StageRules", package: "Stage"),
      ]),
  ]
)
