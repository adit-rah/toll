// swift-tools-version: 6.0
import PackageDescription

// What happens as the app opens, in order, and the one set of parts its screens are given. Only the
// app loads it: an extension starts the lock and nothing else.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")
let earlier = Target.Dependency.product(name: "EarlierFiles", package: "SavedFiles")
let saved = Target.Dependency.product(name: "SavedFiles", package: "SavedFiles")

let package = Package(
  name: "Start",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Start", targets: ["Start"]),
    .library(name: "StartDevice", targets: ["StartDevice"]),
  ],
  dependencies: [
    .package(path: "../Lock"),
    .package(path: "../Messages"),
    .package(path: "../PlanEngine"),
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
    .package(path: "../Trouble"),
    // For a test: it writes and reads a filled-in value of everything that's kept.
    .package(path: "../Friends"),
    .package(path: "../PostOffice"),
  ],
  targets: [
    // The order, and what each failure turns off. It touches nothing itself.
    .target(name: "Start", dependencies: [promises, earlier, saved]),
    // The real parts, and the list of what still stands in for one.
    .target(
      name: "StartDevice",
      dependencies: [
        "Start", promises, earlier, saved,
        .product(name: "StandIns", package: "Promises"),
        .product(name: "SavedFilesDevice", package: "SavedFiles"),
        .product(name: "OpeningOnPhone", package: "Trouble"),
        .product(name: "Keeping", package: "Trouble"),
        .product(name: "Trouble", package: "Trouble"),
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "PlanEngineDevice", package: "PlanEngine"),
        .product(name: "Messages", package: "Messages"),
        .product(name: "MessagesDevice", package: "Messages"),
      ]),
    .testTarget(
      name: "StartTests",
      dependencies: [
        "Start", promises, earlier, saved, .product(name: "StandIns", package: "Promises"),
        .product(name: "LockRules", package: "Lock"),
        .product(name: "LockDevice", package: "Lock"),
      ]),
    // Nothing that's kept is lost by reading it back.
    .testTarget(
      name: "KeptTests",
      dependencies: [
        "StartDevice", promises, saved,
        .product(name: "Keeping", package: "Trouble"),
        .product(name: "Trouble", package: "Trouble"),
        .product(name: "Friends", package: "Friends"),
        .product(name: "LockRules", package: "Lock"),
        .product(name: "Messages", package: "Messages"),
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "PostOffice", package: "PostOffice"),
        .product(name: "Sealing", package: "PostOffice"),
      ]),
  ]
)
