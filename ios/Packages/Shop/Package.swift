// swift-tools-version: 6.0
import PackageDescription

// Which windows someone has and how, when they're sold, and the thin layer over Apple's store. The
// rules are pure and tested on Linux. Only `ShopStore` loads StoreKit.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")

let package = Package(
  name: "Shop",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "ShopRules", targets: ["ShopRules"]),
    .library(name: "ShopStore", targets: ["ShopStore"]),
  ],
  dependencies: [.package(path: "../Promises")],
  targets: [
    .target(name: "ShopRules", dependencies: [promises]),
    .target(name: "ShopStore", dependencies: ["ShopRules", promises]),
    .testTarget(name: "ShopStoreTests", dependencies: ["ShopStore", "ShopRules"]),
    .testTarget(
      name: "ShopRulesTests",
      dependencies: ["ShopRules", promises, .product(name: "StandIns", package: "Promises")]),
  ]
)
