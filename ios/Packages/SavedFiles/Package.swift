// swift-tools-version: 6.0
import PackageDescription

// Every file and stored value the app writes: one list of them, reading and writing them safely,
// "Delete everything", and reading what the app before this one left.
//
// Its tests read every package.
let package = Package(
  name: "SavedFiles",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    // Reads the earlier app's files. It opens nothing itself and is small enough for the monitor.
    .library(name: "EarlierFiles", targets: ["EarlierFiles"]),
    .library(name: "SavedFiles", targets: ["SavedFiles"]),
    // What touches the phone. Only the app loads it.
    .library(name: "SavedFilesDevice", targets: ["SavedFilesDevice"]),
  ],
  dependencies: [
    .package(path: "../Promises"),
    // Tests only: the list is checked against what these say and really write.
    .package(path: "../PlanEngine"),
    .package(path: "../Messages"),
    .package(path: "../PostOffice"),
  ],
  targets: [
    .target(name: "EarlierFiles", dependencies: [.product(name: "Promises", package: "Promises")]),
    .target(
      name: "SavedFiles",
      dependencies: ["EarlierFiles", .product(name: "Promises", package: "Promises")]),
    .target(
      name: "SavedFilesDevice",
      dependencies: [
        "EarlierFiles", "SavedFiles", .product(name: "Promises", package: "Promises"),
      ]),
    .testTarget(
      name: "EarlierFilesTests",
      dependencies: ["EarlierFiles", .product(name: "Promises", package: "Promises")],
      // A sample of every format the earlier app's file has had, kept forever.
      resources: [.copy("Samples")]),
    .testTarget(
      name: "SavedFilesTests",
      dependencies: [
        "EarlierFiles", "SavedFiles", "SavedFilesDevice",
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "PlanEngineDevice", package: "PlanEngine"),
        .product(name: "Messages", package: "Messages"),
        .product(name: "PostOffice", package: "PostOffice"),
      ]),
  ]
)
