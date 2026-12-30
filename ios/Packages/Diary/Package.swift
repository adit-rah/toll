// swift-tools-version: 6.0
import PackageDescription

// "What happened": the app's last steps by name and time, for the developers' page in `Next`. A release
// has neither. Nothing in the app reads it to decide anything, and what it may hold is in `Quiet`.
let package = Package(
  name: "Diary",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "Diary", targets: ["Diary"])],
  dependencies: [
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
    .package(path: "../Stage"),
  ],
  targets: [
    .target(
      name: "Diary",
      dependencies: [
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "StageRules", package: "Stage"),
      ]),
    .testTarget(
      name: "DiaryTests",
      dependencies: [
        "Diary", .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "StageRules", package: "Stage"),
      ]),
  ]
)
