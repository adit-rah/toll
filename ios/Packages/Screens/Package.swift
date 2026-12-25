// swift-tools-version: 6.0
import PackageDescription

// Every page of the app, as data: what it says and what each tap does. No SwiftUI, no files, no clock,
// so a whole flow is tested on Linux at any hour of any night. The stage draws them.
//
// One line a feature, in order of the alphabet. `Setup` is Sources/SetupPages and
// Tests/SetupPagesTests, both needed. Then add the feature to `AllPages`.
let features: [String] = ["Friends", "Invite"]

let pages: [Target.Dependency] = [
  .product(name: "Promises", package: "Promises"),
  .product(name: "Words", package: "Look"),
]
/// The Friends tab before there's anyone to show is the invitation's.
let more: [String: [Target.Dependency]] = ["Friends": ["InvitePages"]]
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
    .library(name: "FriendsPages", targets: ["FriendsPages"]),
    .library(name: "InvitePages", targets: ["InvitePages"]),
  ],
  dependencies: [
    .package(path: "../Look"),
    .package(path: "../Promises"),
    .package(path: "../Proof"),
    .package(path: "../Stage"),
  ],
  targets: features.flatMap { name -> [Target] in
    [
      .target(name: "\(name)Pages", dependencies: pages + (more[name] ?? [])),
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
