// swift-tools-version: 6.0
import PackageDescription

// The app opens the package `Next`. The screens here are the earlier version's, reached only by a
// debug launch with `-TollDemo`, until they're deleted.
let package = Package(
  name: "TollFeatures",
  platforms: [.iOS("26.5")],
  products: [.library(name: "TollFeatures", targets: ["TollFeatures"])],
  dependencies: [
    .package(path: "../Next"),
    .package(path: "../TollCore"),
    .package(path: "../TollData"),
    .package(path: "../TollUI"),
  ],
  targets: [
    .target(
      name: "TollFeatures",
      dependencies: [
        .product(name: "Next", package: "Next"),
        .product(name: "TollCore", package: "TollCore"),
        .product(name: "TollScreenTime", package: "TollCore"),
        .product(name: "TollData", package: "TollData"),
        .product(name: "TollUI", package: "TollUI"),
      ]
    )
  ]
)
