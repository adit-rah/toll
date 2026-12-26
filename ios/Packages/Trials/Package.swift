// swift-tools-version: 6.0
import PackageDescription

// The 10-day tests: two habits, 5 days of each in a mixed order, and the nights side by side. Rules
// only. It's given the time and its dice, and never says which was better.
let package = Package(
  name: "Trials",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "Trials", targets: ["Trials"])],
  dependencies: [.package(path: "../Promises")],
  targets: [
    .target(name: "Trials", dependencies: [.product(name: "Promises", package: "Promises")]),
    .testTarget(
      name: "TrialsTests",
      dependencies: [
        "Trials",
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ]),
  ]
)
