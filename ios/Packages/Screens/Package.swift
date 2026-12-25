// swift-tools-version: 6.0
import PackageDescription

// Every page of the app, as data: what it says and what each tap does. No SwiftUI, no files, no clock,
// so a whole flow is tested on Linux at any hour of any night. The stage draws them.
//
// One line a feature, in order of the alphabet. `Setup` is Sources/SetupPages and
// Tests/SetupPagesTests, both needed. Then add the feature to `AllPages`.
let features: [String] = [
  "Health",
  "Setup",
]

let pages: [Target.Dependency] = [
  .product(name: "Promises", package: "Promises"),
  .product(name: "Words", package: "Look"),
]
let testing: [Target.Dependency] = [
  "ScreenCheck",
  .product(name: "StandIns", package: "Promises"),
  // The real plan, so a test sees what an answer does and not only that it was sent.
  .product(name: "PlanEngine", package: "PlanEngine"),
  // The real lock, so a time on a page is held to what the lock then does.
  .product(name: "LockRules", package: "Lock"),
  .product(name: "LockDevice", package: "Lock"),
  // And the real messages, for the offers the plan leaves to them.
  .product(name: "Messages", package: "Messages"),
]

let package = Package(
  name: "Screens",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "AllPages", targets: ["AllPages"])],
  dependencies: [
    .package(path: "../Lock"),
    .package(path: "../Look"),
    .package(path: "../Messages"),
    .package(path: "../PlanEngine"),
    .package(path: "../Promises"),
    .package(path: "../Proof"),
    .package(path: "../Stage"),
  ],
  targets: features.flatMap { name -> [Target] in
    [
      .target(name: "\(name)Pages", dependencies: pages),
      .testTarget(
        name: "\(name)PagesTests", dependencies: [.byName(name: "\(name)Pages")] + pages + testing),
    ]
  } + [
    .target(
      name: "AllPages",
      dependencies: features.map { .byName(name: "\($0)Pages") } + [
        .product(name: "Promises", package: "Promises"),
        .product(name: "StageRules", package: "Stage"),
      ]),
    // For tests only: it taps everything on every page.
    .target(
      name: "ScreenCheck",
      dependencies: [
        .product(name: "Promises", package: "Promises"),
        .product(name: "Proof", package: "Proof"),
      ]),
    .testTarget(name: "AllPagesTests", dependencies: ["AllPages"] + pages + testing),
  ]
)
