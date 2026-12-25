// swift-tools-version: 6.0
import PackageDescription

// When apps lock and unlock, and the record of it. Foundation only, so it runs on Linux and in every
// extension. It knows nothing about words, widgets, plans, prices or pictures: whoever has more to
// keep or decide wraps it (`LockHost`).
let package = Package(
  name: "Lock",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "LockRules", targets: ["LockRules"]),
    // The lock on an iPhone: Apple's calls, the lock's files and the clock.
    .library(name: "LockDevice", targets: ["LockDevice"]),
    // The same with what only the app needs: the picker, and asking about access.
    .library(name: "LockInApp", targets: ["LockInApp"]),
    .library(name: "Lock", targets: ["Lock"]),
    // Screen Time, DeviceActivity and the clock. Apart, because loading it loads Apple's frameworks.
    .library(name: "LockOnPhone", targets: ["LockOnPhone"]),
  ],
  dependencies: [.package(path: "../Promises")],
  targets: [
    // The lock from here on. `Lock` and `LockOnPhone` are the one on phones today, and go with it.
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
