// swift-tools-version: 6.0
import PackageDescription

// The app's root: it opens the package `Next`, and ends what the earlier version's lock left
// running.
let package = Package(
  name: "TollFeatures",
  platforms: [.iOS("26.5")],
  products: [.library(name: "TollFeatures", targets: ["TollFeatures"])],
  dependencies: [
    .package(path: "../Next"),
    .package(path: "../TollCore"),
    .package(path: "../TollData"),
  ],
  targets: [
    .target(
      name: "TollFeatures",
      dependencies: [
        .product(name: "Next", package: "Next"),
        .product(name: "TollCore", package: "TollCore"),
        .product(name: "TollScreenTime", package: "TollCore"),
        .product(name: "TollData", package: "TollData"),
      ]
    )
  ]
)
