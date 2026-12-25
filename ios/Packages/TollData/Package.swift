// swift-tools-version: 6.0
import PackageDescription

// What's left of the earlier version's adapters: reading its copy of the nights in the Keychain,
// and ending its location conditions.
let package = Package(
  name: "TollData",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "TollData", targets: ["TollData"])],
  dependencies: [.package(path: "../TollCore")],
  targets: [
    .target(name: "TollData", dependencies: [.product(name: "TollCore", package: "TollCore")])
  ]
)
