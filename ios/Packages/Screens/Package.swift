// swift-tools-version: 6.0
import PackageDescription

// Every page of the app, as data: what it says and what each tap does. No SwiftUI, no files, no clock,
// so a whole flow is tested on Linux at any hour of any night. The stage draws them.
//
// One line a feature, in order of the alphabet. `Setup` is Sources/SetupPages and
// Tests/SetupPagesTests, both needed. Then add the feature to `AllPages`.
let features: [String] = [
  "CantSleep", "Health", "Home", "Invite", "Learn", "Locked", "LockSettings", "Plan", "Question",
  "Settings", "Setup", "Sunday",
]

let pages: [Target.Dependency] = [
  .product(name: "Promises", package: "Promises"),
  .product(name: "Words", package: "Look"),
]
// What one feature loads beyond the rest, and what only its tests do.
let more: [String: [Target.Dependency]] = [
  "Home": [.product(name: "SafetyCheck", package: "Messages")],
  "LockSettings": [.byName(name: "HomePages")],
  "Plan": [.product(name: "PlanEngine", package: "PlanEngine")],
  "Sunday": [.product(name: "PlanEngine", package: "PlanEngine")],
]
let messages = Target.Dependency.product(name: "Messages", package: "Messages")
// The real plan and lock, so a test sees what an answer does and not only that it was sent.
let real: [Target.Dependency] = [
  messages,
  .product(name: "PlanEngine", package: "PlanEngine"),
  .product(name: "LockRules", package: "Lock"),
  .product(name: "LockDevice", package: "Lock"),
]
let moreForTests: [String: [Target.Dependency]] = [
  "Health": real,
  "Home": [messages],
  "Plan": [
    .product(name: "PlanEngine", package: "PlanEngine"),
    .product(name: "LockRules", package: "Lock"),
  ],
  "Question": [
    .product(name: "PlanEngine", package: "PlanEngine"),
    .product(name: "Messages", package: "Messages"),
  ],
  "Settings": [
    .byName(name: "LearnPages"), messages,
    .product(name: "SavedFiles", package: "SavedFiles"),
  ],
  "Setup": real,
  "Sunday": [.product(name: "PlanEngine", package: "PlanEngine")],
]
let testing: [Target.Dependency] = [
  "ScreenCheck",
  .product(name: "StandIns", package: "Promises"),
]

let package = Package(
  name: "Screens",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  // `CantSleepPages` also for what speaks its words.
  products: [
    .library(name: "AllPages", targets: ["AllPages"]),
    .library(name: "CantSleepPages", targets: ["CantSleepPages"]),
    // What's kept for these two is named by whoever keeps it.
    .library(name: "HealthPages", targets: ["HealthPages"]),
    .library(name: "LockSettingsPages", targets: ["LockSettingsPages"]),
    .library(name: "PlanPages", targets: ["PlanPages"]),
    .library(name: "QuestionPages", targets: ["QuestionPages"]),
    .library(name: "SundayPages", targets: ["SundayPages"]),
    .library(name: "SettingsPages", targets: ["SettingsPages"]),
    .library(name: "SetupPages", targets: ["SetupPages"]),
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
        "LearnPages", "SettingsPages",
        .product(name: "PlanEngineDevice", package: "PlanEngine"),
        .product(name: "SavedFiles", package: "SavedFiles"),
      ] + real + pages + testing),
  ]
)
