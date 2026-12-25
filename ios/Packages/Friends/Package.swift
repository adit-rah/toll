// swift-tools-version: 6.0
import PackageDescription

// Who has a window up, their hour, and the notes between them. Foundation only: it's given the time, a
// calendar, new passes and a place to keep its list, and the post office carries what it says.
let package = Package(
  name: "Friends",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Friends", targets: ["Friends"]),
    .library(name: "FriendsDevice", targets: ["FriendsDevice"]),
  ],
  dependencies: [
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
    // For tests: the made-up groups.
    .package(path: "../Proof"),
  ],
  targets: [
    .target(name: "Friends", dependencies: [.product(name: "Promises", package: "Promises")]),
    .target(
      name: "FriendsDevice",
      dependencies: [
        "Friends",
        .product(name: "Promises", package: "Promises"),
        .product(name: "SavedFiles", package: "SavedFiles"),
      ]),
    .testTarget(
      name: "FriendsTests",
      dependencies: [
        "Friends", "FriendsDevice",
        .product(name: "Promises", package: "Promises"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "Proof", package: "Proof"),
      ]),
  ]
)
