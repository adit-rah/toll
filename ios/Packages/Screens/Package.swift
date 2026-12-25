// swift-tools-version: 6.0
import PackageDescription

// Every page of the app, as data: what it says and what each tap does. No SwiftUI, no files, no clock,
// so a whole flow is tested on Linux at any hour of any night. The stage draws them.
//
// One line a feature, in order of the alphabet. `Setup` is Sources/SetupPages and
// Tests/SetupPagesTests, both needed. Then add the feature to `AllPages`.
let features: [String] = ["Home", "Learn", "LockSettings", "Settings"]

let pages: [Target.Dependency] = [
  .product(name: "Promises", package: "Promises"),
  .product(name: "Words", package: "Look"),
]
// What one feature loads beyond the rest, and what only its tests do.
let more: [String: [Target.Dependency]] = [
  "Home": [.product(name: "SafetyCheck", package: "Messages")],
  "LockSettings": [.byName(name: "HomePages")],
]
let moreForTests: [String: [Target.Dependency]] = [
  "Home": [.product(name: "Messages", package: "Messages")],
  "Settings": [
    .byName(name: "LearnPages"),
    .product(name: "Messages", package: "Messages"),
    .product(name: "SavedFiles", package: "SavedFiles"),
  ],
]
let testing: [Target.Dependency] = [
  "ScreenCheck",
  .product(name: "StandIns", package: "Promises"),
]

let package = Package(
  name: "Screens",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "AllPages", targets: ["AllPages"])],
  dependencies: [
    // For tests only: the pages on the real lock and the real plan.
    .package(path: "../Lock"),
    .package(path: "../PlanEngine"),
    .package(path: "../Look"),
    .package(path: "../Messages"),
    .package(path: "../Promises"),
    .package(path: "../Proof"),
    .package(path: "../SavedFiles"),
    .package(path: "../Stage"),
  ],
  targets: features.flatMap { name -> [Target] in
    [
      .target(name: "\(name)Pages", dependencies: pages + (more[name] ?? [])),
      .testTarget(
        name: "\(name)PagesTests",
        dependencies: [.byName(name: "\(name)Pages")] + pages + testing + (more[name] ?? [])
          + (moreForTests[name] ?? [])),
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
    .testTarget(
      name: "SettingsOnRealLockTests",
      dependencies: [
        "LearnPages", "SettingsPages", .product(name: "LockRules", package: "Lock"),
        .product(name: "LockDevice", package: "Lock"),
        .product(name: "PlanEngine", package: "PlanEngine"),
        .product(name: "PlanEngineDevice", package: "PlanEngine"),
        .product(name: "SavedFiles", package: "SavedFiles"),
      ] + pages + testing),
  ]
)
