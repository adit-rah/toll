// swift-tools-version: 6.0
import PackageDescription

// What's left of the earlier version's adapters: ending its location conditions.
let package = Package(
  name: "TollData",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "TollData", targets: ["TollData"])],
  targets: [.target(name: "TollData")]
)
