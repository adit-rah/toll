// swift-tools-version: 6.0
import PackageDescription

// The app's root: it opens the package `Next`. `TollData` stops watching the earlier version's places.
let package = Package(
  name: "TollFeatures",
  platforms: [.iOS("26.5")],
  products: [.library(name: "TollFeatures", targets: ["TollFeatures"])],
  dependencies: [
    .package(path: "../Lock"),
    .package(path: "../Next"),
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
    .package(path: "../Start"),
    .package(path: "../TollData"),
  ],
  targets: [
    .target(
      name: "TollFeatures",
      dependencies: [
        .product(name: "LockInApp", package: "Lock"),
        .product(name: "Next", package: "Next"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "EarlierFiles", package: "SavedFiles"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "Start", package: "Start"),
        .product(name: "StartDevice", package: "Start"),
        .product(name: "TollData", package: "TollData"),
      ]
    )
  ]
)
