// swift-tools-version: 6.0
import PackageDescription

// The one part that works out a time and says why. The rules are Foundation only and touch no file;
// PlanEngineDevice keeps plan.json in a folder it's given, and is that file's only writer.
let package = Package(
  name: "PlanEngine",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "PlanEngine", targets: ["PlanEngine"]),
    .library(name: "PlanEngineDevice", targets: ["PlanEngineDevice"]),
  ],
  dependencies: [.package(path: "../Look"), .package(path: "../Promises")],
  targets: [
    .target(
      name: "PlanEngine",
      dependencies: [
        .product(name: "Promises", package: "Promises"), .product(name: "Words", package: "Look"),
      ]),
    .target(
      name: "PlanEngineDevice",
      dependencies: ["PlanEngine", .product(name: "Promises", package: "Promises")]),
    .testTarget(
      name: "PlanEngineTests",
      dependencies: [
        "PlanEngine",
        "PlanEngineDevice",
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ],
      exclude: ["make-fixture.py"],
      resources: [.copy("Fixtures")]),
  ]
)
