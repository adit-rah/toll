// swift-tools-version: 6.0
import PackageDescription

// What the parts of the app give each other, as types. Foundation only, so every part and every
// extension can load it. A change here is its own pull request, agreed with the owners on both sides.
let package = Package(
  name: "Promises",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Promises", targets: ["Promises"]),
    // What a page is made of. Only what builds or draws pages loads it.
    .library(name: "Pages", targets: ["Pages"]),
    // A stand-in for each part, and twelve made-up people. For tests, previews and the unfinished app, never a store build.
    .library(name: "StandIns", targets: ["StandIns"]),
  ],
  targets: [
    .target(name: "Promises"),
    .target(name: "Pages", dependencies: ["Promises"]),
    .target(name: "StandIns", dependencies: ["Promises"]),
    .testTarget(name: "PromisesTests", dependencies: ["Promises", "StandIns"]),
  ]
)
