// swift-tools-version: 6.0
import PackageDescription

// The app's root: it opens `RunningApp`, hands it what `Next` holds, and joins the lock to the app's start.
let package = Package(
  name: "AppRoot",
  platforms: [.iOS("26.5")],
  products: [.library(name: "AppRootOnPhone", targets: ["AppRootOnPhone"])],
  dependencies: [
    .package(path: "../Lock"),
    .package(path: "../Next"),
    .package(path: "../RunningApp"),
    .package(path: "../Promises"),
    .package(path: "../Stage"),
    .package(path: "../SavedFiles"),
    .package(path: "../Screens"),
    .package(path: "../Start"),
    .package(path: "../Trouble"),
  ],
  targets: [
    .target(
      name: "AppRootOnPhone",
      dependencies: [
        .product(name: "AllPages", package: "Screens"),
        .product(name: "LockInApp", package: "Lock"),
        .product(name: "Next", package: "Next"),
        .product(name: "RunningApp", package: "RunningApp"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "Stage", package: "Stage"),
        .product(name: "EarlierFiles", package: "SavedFiles"),
        .product(name: "SavedFiles", package: "SavedFiles"),
        .product(name: "Start", package: "Start"),
        .product(name: "StartDevice", package: "Start"),
        .product(name: "LockMind", package: "Start"),
        .product(name: "Opening", package: "Trouble"),
        .product(name: "OpeningOnPhone", package: "Trouble"),
        .product(name: "PlainPages", package: "Trouble"),
        .product(name: "Trouble", package: "Trouble"),
      ]
    )
  ]
)
