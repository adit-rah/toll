// swift-tools-version: 6.0
import PackageDescription

// The app's root: it opens the package `Next`. It also joins the lock to the app's start.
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
      ]
    )
  ]
)
