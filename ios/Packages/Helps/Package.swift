// swift-tools-version: 6.0
import PackageDescription

// Which test is most worth offering someone next, and what a finished test can plainly say. Pure
// rules: they're given nights, times and a few flags, and dice. They read nothing and keep nothing.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")

let trials = Target.Dependency.product(name: "Trials", package: "Trials")

let package = Package(
  name: "Helps",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "Helps", targets: ["Helps"])],
  dependencies: [.package(path: "../Promises"), .package(path: "../Trials")],
  targets: [
    .target(
      name: "Helps", dependencies: [promises, trials]),
    .testTarget(name: "HelpsTests", dependencies: ["Helps", promises, trials]),
  ]
)
