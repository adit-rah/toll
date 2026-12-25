// swift-tools-version: 6.0
import PackageDescription

// What speaks "Play something to listen to". The words, their timing and when it stops are the
// page's own rule; this says them, and is the only part that plays sound with Apple's speech.
let package = Package(
  name: "Voice",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Voice", targets: ["Voice"]),
    .library(name: "VoiceDevice", targets: ["VoiceDevice"]),
  ],
  dependencies: [
    .package(path: "../Promises"),
    .package(path: "../Screens"),
  ],
  targets: [
    .target(
      name: "Voice",
      dependencies: [
        .product(name: "CantSleepPages", package: "Screens"),
        .product(name: "Promises", package: "Promises"),
      ]),
    // Apple's frameworks, with no rule in them.
    .target(name: "VoiceDevice", dependencies: ["Voice"]),
    .testTarget(
      name: "VoiceTests",
      dependencies: [
        "Voice",
        .product(name: "CantSleepPages", package: "Screens"),
        .product(name: "Promises", package: "Promises"),
      ]),
  ]
)
