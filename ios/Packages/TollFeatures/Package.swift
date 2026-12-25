// swift-tools-version: 6.0
import PackageDescription

// The app's root: it opens the package `Next`. `TollData` stops watching the earlier version's places.
let package = Package(
  name: "TollFeatures",
  platforms: [.iOS("26.5")],
  products: [.library(name: "TollFeatures", targets: ["TollFeatures"])],
  dependencies: [
    .package(path: "../Next"),
    .package(path: "../TollData"),
  ],
  targets: [
    .target(
      name: "TollFeatures",
      dependencies: [
        .product(name: "Next", package: "Next"),
        .product(name: "TollData", package: "TollData"),
      ]
    )
  ]
)
