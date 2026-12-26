// swift-tools-version: 6.0
import PackageDescription

// What Apple Health has about sleep, turned into nights. The rules are Foundation only and keep
// nothing; SleepRecordDevice asks Health, which only the app loads.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")

let package = Package(
  name: "SleepRecord",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "SleepRecord", targets: ["SleepRecord"]),
    .library(name: "SleepRecordDevice", targets: ["SleepRecordDevice"]),
  ],
  dependencies: [
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
    // Tests only: what's read here has to be what the plan can use.
    .package(path: "../PlanEngine"),
  ],
  targets: [
    .target(name: "SleepRecord", dependencies: [promises]),
    .target(
      name: "SleepRecordDevice",
      dependencies: [
        "SleepRecord", promises,
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "SavedFilesDevice", package: "SavedFiles"),
      ]),
    .testTarget(
      name: "SleepRecordTests",
      dependencies: [
        "SleepRecord", "SleepRecordDevice", promises,
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "PlanEngine", package: "PlanEngine"),
      ]),
  ]
)
