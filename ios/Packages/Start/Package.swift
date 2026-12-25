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
        .product(name: "Messages", package: "Messages"),
      ]),
  ]
)
