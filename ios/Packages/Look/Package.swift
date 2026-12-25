// swift-tools-version: 6.0
import PackageDescription

// What the app says and how it looks, as values. `Words` is Foundation only. `Look` keeps its values
// in files that build anywhere and its SwiftUI behind `#if canImport(SwiftUI)`, so tests run on Linux.
let package = Package(
  name: "Look",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Words", targets: ["Words"]),
    .library(name: "Look", targets: ["Look"]),
  ],
  dependencies: [
    .package(path: "../Promises")
  ],
  targets: [
    .target(name: "Words", dependencies: [.product(name: "Promises", package: "Promises")]),
    .target(name: "Look", resources: [.copy("Fonts")]),
    .testTarget(
      name: "WordsTests", dependencies: ["Words", .product(name: "Promises", package: "Promises")]),
    .testTarget(name: "LookTests", dependencies: ["Look"]),
  ]
)
