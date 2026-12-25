// swift-tools-version: 6.0
import PackageDescription

// The app, put together from its parts. TollFeatures opens it. A part joins by adding its package
// here.
let package = Package(
  name: "Next",
  platforms: [.iOS("26.5")],
  products: [.library(name: "Next", targets: ["Next"])],
  dependencies: [
    .package(path: "../Look"),
    .package(path: "../PlanEngine"),
    .package(path: "../Promises"),
    .package(path: "../SavedFiles"),
    .package(path: "../Windows"),
    .package(path: "../Messages"),
  ],
  targets: [
    .target(
      name: "Next",
      dependencies: [
        .product(name: "Look", package: "Look"),
        .product(name: "Words", package: "Look"),
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "PlanEngineDevice", package: "PlanEngine"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "EarlierFiles", package: "SavedFiles"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "SavedFilesDevice", package: "SavedFiles"),
        .product(name: "WindowDrawing", package: "Windows"),
        .product(name: "WindowEngine", package: "Windows"),
        .product(name: "Messages", package: "Messages"),
        .product(name: "MessagesDevice", package: "Messages"),
      ])
  ]
)
