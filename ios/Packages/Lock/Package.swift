// swift-tools-version: 6.0
import PackageDescription

// When apps lock and unlock, and the record of it. Foundation only, so it runs on Linux and in every
// extension. It knows nothing about words, widgets, plans, prices or pictures: whoever has more to
// keep or decide wraps it (`LockHost`).
let package = Package(
  name: "Lock",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Lock", targets: ["Lock"]),
    // Screen Time, DeviceActivity and the clock. Apart, because loading it loads Apple's frameworks.
    .library(name: "LockOnPhone", targets: ["LockOnPhone"]),
  ],
  targets: [
    .target(name: "Lock"),
    .target(name: "LockOnPhone", dependencies: ["Lock"]),
    .testTarget(name: "LockTests", dependencies: ["Lock"]),
  ]
)
