// swift-tools-version: 6.0
import PackageDescription

// Checks the other parts against made-up lives and walks their pages. Never loaded by the app: only
// its own tests and the tests of other parts use it.
let package = Package(
  name: "Proof",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "Proof", targets: ["Proof"])],
  dependencies: [
    .package(path: "../Promises"),
    .package(path: "../Lock"),
  ],
  targets: [
    .target(
      name: "Proof",
      dependencies: [
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ]),
    .testTarget(
      name: "ProofTests",
      dependencies: [
        "Proof",
        .product(name: "LockRules", package: "Lock"),
        .product(name: "LockDevice", package: "Lock"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "Pages", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ]),
  ]
)
