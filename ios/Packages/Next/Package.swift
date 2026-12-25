// swift-tools-version: 6.0
import PackageDescription

// The new app, put together from its parts while they're unfinished. Only TollFeatures loads it, and
// only when TOLL_UNFINISHED=1, so no release holds it (docs/releasing.md). A part joins by adding its
// package here. When everything is finished, this is the app.
let package = Package(
  name: "Next",
  platforms: [.iOS("26.5")],
  products: [.library(name: "Next", targets: ["Next"])],
  dependencies: [
    .package(path: "../Look"),
    .package(path: "../Promises"),
    .package(path: "../Windows"),
    .package(path: "../PostOffice"),
  ],
  targets: [
    .target(
      name: "Next",
      dependencies: [
        .product(name: "Look", package: "Look"),
        .product(name: "Words", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "PostOffice", package: "PostOffice"),
        .product(name: "PostOfficeDevice", package: "PostOffice"),
        .product(name: "Sealing", package: "PostOffice"),
        .product(name: "WindowDrawing", package: "Windows"),
        .product(name: "WindowEngine", package: "Windows"),
      ])
  ]
)
