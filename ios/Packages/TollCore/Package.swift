// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "TollCore",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "TollCore", targets: ["TollCore"]),
    .library(name: "TollScreenTime", targets: ["TollScreenTime"]),
  ],
  dependencies: [
    .package(path: "../Lock"),
    // Tests only: the night record must decode as the sleep model reads it (#51). The app's TollCore
    // doesn't link it.
    .package(path: "../SleepModel"),
  ],
  targets: [
    .target(name: "TollCore", dependencies: ["Lock"]),
    .target(
      name: "TollScreenTime",
      dependencies: ["TollCore", "Lock", .product(name: "LockOnPhone", package: "Lock")]),
    .testTarget(
      name: "TollCoreTests",
      dependencies: ["TollCore", .product(name: "SleepModel", package: "SleepModel")],
      // A sample of every format the state file has had, kept forever (#140).
      resources: [.copy("Fixtures")]),
  ]
)
