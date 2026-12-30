// swift-tools-version: 6.0
import PackageDescription

// Which one thing the app says at a moment, and the only part that can interrupt someone.
let package = Package(
  name: "Messages",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Messages", targets: ["Messages"]),
    .library(name: "SafetyCheck", targets: ["SafetyCheck"]),
    .library(name: "MessagesDevice", targets: ["MessagesDevice"]),
  ],
  dependencies: [
    // Whether an alarm comes is the alarm's to say.
    .package(path: "../Alarm"),
    .package(path: "../Look"),
    .package(path: "../Promises"),
    // For the tests only: the plan and the messages are tried together.
    .package(path: "../PlanEngine"),
  ],
  targets: [
    // The only code that can approve a message.
    .target(name: "SafetyCheck", dependencies: [.product(name: "Promises", package: "Promises")]),
    .target(
      name: "Messages",
      dependencies: [
        "SafetyCheck", .product(name: "Alarm", package: "Alarm"),
        .product(name: "Promises", package: "Promises"), .product(name: "Words", package: "Look"),
      ]),
    // Apple's frameworks, with no rule in them.
    .target(
      name: "MessagesDevice",
      dependencies: ["Messages", .product(name: "Promises", package: "Promises")]),
    .testTarget(
      name: "SafetyCheckTests",
      dependencies: ["SafetyCheck", .product(name: "Promises", package: "Promises")]),
    .testTarget(
      name: "MessagesTests",
      dependencies: [
        "Messages", "SafetyCheck",
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ]),
  ]
)
