// swift-tools-version: 6.0
import PackageDescription

// Free time and tomorrow's tasks: what's kept of them, and what tonight's free time is. It asks the
// lock for nothing and tells it nothing.
let package = Package(
  name: "Evening",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Evening", targets: ["Evening"]),
    .library(name: "EveningDevice", targets: ["EveningDevice"]),
  ],
  dependencies: [
    .package(path: "../PlanEngine"),
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
  ],
  targets: [
    .target(
      name: "Evening",
      dependencies: [
        .product(name: "Promises", package: "Promises"),
        .product(name: "SavedFiles", package: "SavedFiles"),
      ]),
    .target(name: "EveningDevice", dependencies: ["Evening"]),
    .testTarget(
      name: "EveningTests",
      dependencies: [
        "Evening",
        // For the tests only: free time is tried on the real plan's nights.
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "SavedFiles", package: "SavedFiles"),
      ]),
  ]
)
