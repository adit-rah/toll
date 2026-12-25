// swift-tools-version: 6.0
import PackageDescription

// An unfinished piece is left out when the app is built. Its module goes in `unfinished`, and code that
// uses it sits in `#if UNFINISHED`. Renders set TOLL_UNFINISHED=1; no release does, and
// ios/scripts/check-unfinished.sh looks in the built app. A finished piece moves to `dependencies`.
let showsUnfinished = Context.environment["TOLL_UNFINISHED"] == "1"
let unfinished: [Target.Dependency] = []

let package = Package(
  name: "TollFeatures",
  platforms: [.iOS("26.5")],
  products: [.library(name: "TollFeatures", targets: ["TollFeatures"])],
  dependencies: [
    .package(path: "../TollCore"),
    .package(path: "../TollData"),
    .package(path: "../TollUI"),
  ],
  targets: [
    .target(
      name: "TollFeatures",
      dependencies: [
        .product(name: "TollCore", package: "TollCore"),
        .product(name: "TollScreenTime", package: "TollCore"),
        .product(name: "TollData", package: "TollData"),
        .product(name: "TollUI", package: "TollUI"),
      ] + (showsUnfinished ? unfinished : []),
      swiftSettings: showsUnfinished ? [.define("UNFINISHED")] : []
    )
  ]
)
