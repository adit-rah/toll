// swift-tools-version: 6.0
import PackageDescription

// The day by the one calendar someone picked: a gap in it, and once a week where the day went. The
// rules see when an event starts and ends, and nothing else about it.
let package = Package(
  name: "TheDay",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "TheDay", targets: ["TheDay"]),
    .library(name: "TheDayDevice", targets: ["TheDayDevice"]),
  ],
  dependencies: [.package(path: "../Look"), .package(path: "../Promises")],
  targets: [
    .target(
      name: "TheDay",
      dependencies: [
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
      ]),
    // iPhone's calendars and its alarm, with no rule in it.
    .target(
      name: "TheDayDevice", dependencies: ["TheDay", .product(name: "Look", package: "Look")]),
    .testTarget(
      name: "TheDayTests",
      dependencies: [
        "TheDay",
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ]),
  ]
)
