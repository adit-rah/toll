// swift-tools-version: 6.0
import PackageDescription

// When apps lock and unlock. It knows nothing about words, widgets, plans, prices or pictures.
let package = Package(
  name: "Lock",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "LockRules", targets: ["LockRules"]),
    // The lock on an iPhone: Apple's calls, the lock's files and the clock.
    .library(name: "LockDevice", targets: ["LockDevice"]),
    // The same with what only the app needs: the picker, and asking about access.
    .library(name: "LockInApp", targets: ["LockInApp"]),
    // The earlier version's lock. Only `TollCore` still loads it, and it goes with that.
    .library(name: "Lock", targets: ["Lock"]),
    .library(name: "LockOnPhone", targets: ["LockOnPhone"]),
  ],
  dependencies: [.package(path: "../Promises")],
  targets: [
    .target(name: "LockRules", dependencies: ["Promises"]),
    .target(name: "LockDevice", dependencies: ["LockRules", "Promises"]),
    .target(name: "LockInApp", dependencies: ["LockDevice", "Promises"]),
    .testTarget(
      name: "LockRulesTests",
      dependencies: [
        "LockRules", "LockDevice", "Promises", .product(name: "StandIns", package: "Promises"),
      ]),
    .target(name: "Lock"),
    .target(name: "LockOnPhone", dependencies: ["Lock"]),
    .testTarget(name: "LockTests", dependencies: ["Lock"]),
  ]
)
