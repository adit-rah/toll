// swift-tools-version: 6.0
import PackageDescription

// When someone is likely to fall asleep and wake tonight, and how often that turned out right. Pure
// rules: they're given the nights and the date, keep nothing, and show nothing.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")

let package = Package(
  name: "Guess",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "Guess", targets: ["Guess"])],
  dependencies: [.package(path: "../Promises")],
  targets: [
    .target(name: "Guess", dependencies: [promises]),
    .testTarget(name: "GuessTests", dependencies: ["Guess", promises]),
  ]
)
