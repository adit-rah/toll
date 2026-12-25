// swift-tools-version: 6.0
import PackageDescription

// The wake-up alarm: which alarms iPhone should hold, and whether it does. It never reads the lock.
let package = Package(
  name: "Alarm",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Alarm", targets: ["Alarm"]),
    .library(name: "AlarmDevice", targets: ["AlarmDevice"]),
  ],
  dependencies: [
    .package(path: "../Look"),
    .package(path: "../Promises"),
  ],
  targets: [
    .target(
      name: "Alarm",
      dependencies: [
        .product(name: "Promises", package: "Promises"), .product(name: "Words", package: "Look"),
      ]),
    // Apple's AlarmKit, with no rule in it.
    .target(
      name: "AlarmDevice",
      dependencies: ["Alarm", .product(name: "Promises", package: "Promises")]),
    .testTarget(
      name: "AlarmTests",
      dependencies: [
        "Alarm",
        .product(name: "Words", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ]),
  ]
)
