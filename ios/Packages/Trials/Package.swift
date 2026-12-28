// swift-tools-version: 6.0
import PackageDescription

// Personal tests. A 10-day one puts two habits side by side and never says which was better. The other
// kind runs one change against ordinary days until its answer is clear.
// Rules only: it's given the time and its dice.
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
