// swift-tools-version: 6.0
import PackageDescription

// Every page of the app, as data: what it says and what each tap does. No SwiftUI, no files, no clock,
// so a whole flow is tested on Linux at any hour of any night. The stage draws them.
//
// One line a feature, in order of the alphabet. `Setup` is Sources/SetupPages and
// Tests/SetupPagesTests, both needed. Then add the feature to `AllPages`.
let features: [String] = [
  "Day", "Home", "Invite", "LockSettings", "Plan", "Question", "Sunday", "Trial",
]

let pages: [Target.Dependency] = [
  .product(name: "Promises", package: "Promises"),
  .product(name: "Words", package: "Look"),
]
// What one feature loads beyond the rest, and what only its tests do.
let more: [String: [Target.Dependency]] = [
  "Day": [.product(name: "TheDay", package: "TheDay")],
  "Home": [.product(name: "SafetyCheck", package: "Messages")],
  "LockSettings": [.byName(name: "HomePages")],
  "Plan": [.product(name: "PlanEngine", package: "PlanEngine")],
  "Sunday": [.product(name: "PlanEngine", package: "PlanEngine")],
  "Trial": [.product(name: "Trials", package: "Trials")],
]
let moreForTests: [String: [Target.Dependency]] = [
  "Home": [.product(name: "Messages", package: "Messages")],
  "Plan": [
    .product(name: "PlanEngine", package: "PlanEngine"),
    .product(name: "LockRules", package: "Lock"),
  ],
  "Question": [
    .product(name: "PlanEngine", package: "PlanEngine"),
    .product(name: "Messages", package: "Messages"),
  ],
  "Sunday": [.product(name: "PlanEngine", package: "PlanEngine")],
]
let testing: [Target.Dependency] = [
  "ScreenCheck",
  .product(name: "StandIns", package: "Promises"),
]

let package = Package(
  name: "Screens",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "AllPages", targets: ["AllPages"]),
    // For the walk from a message to a hung window, which runs it over the real Friends.
    .library(name: "InvitePages", targets: ["InvitePages"]),
  ],
  dependencies: [
    .package(path: "../Lock"),
    .package(path: "../Look"),
    .package(path: "../Messages"),
    .package(path: "../PlanEngine"),
    .package(path: "../Promises"),
    .package(path: "../Proof"),
    .package(path: "../Stage"),
    .package(path: "../TheDay"),
    .package(path: "../Trials"),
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
  ]
)
