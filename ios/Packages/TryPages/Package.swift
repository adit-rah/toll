// swift-tools-version: 6.0
import PackageDescription

// For trying pages before there's an app behind them: which made-up moment a name asks for, and
// stand-ins that keep what was done to them. `Next` draws it.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")
let alarm = Target.Dependency.product(name: "Alarm", package: "Alarm")
let standIns = Target.Dependency.product(name: "StandIns", package: "Promises")

let package = Package(
  name: "TryPages",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "TryPages", targets: ["TryPages"])],
  dependencies: [.package(path: "../Alarm"), .package(path: "../Promises"), .package(path: "../Shop")],
  targets: [
    .target(
      name: "TryPages",
      dependencies: [alarm, promises, standIns, .product(name: "ShopRules", package: "Shop")]),
    .testTarget(name: "TryPagesTests", dependencies: ["TryPages", alarm, promises, standIns]),
  ]
)
