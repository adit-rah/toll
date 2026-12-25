// swift-tools-version: 6.0
import PackageDescription

// The page someone without the app sees when they tap an invitation: plain files, one for each look a
// link can name, with no script. The app loads none of this. README.md says how to write them out.
let package = Package(
  name: "InvitePage",
  platforms: [.macOS(.v15)],
  dependencies: [
    // The last three are for the test that walks from a message to a hung window.
    .package(path: "../Look"),
    .package(path: "../Promises"),
    .package(path: "../Windows"),
    .package(path: "../Friends"),
    .package(path: "../PostOffice"),
    .package(path: "../Screens"),
  ],
  targets: [
    .target(
      name: "InvitePage",
      dependencies: [
        .product(name: "Look", package: "Look"),
        .product(name: "Words", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "WindowEngine", package: "Windows"),
      ]),
    .executableTarget(
      name: "invite-page",
      dependencies: ["InvitePage", .product(name: "Look", package: "Look")]),
    .testTarget(
      name: "InvitePageTests",
      dependencies: [
        "InvitePage", .product(name: "Words", package: "Look"),
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
        .product(name: "Friends", package: "Friends"),
        .product(name: "FriendsPages", package: "Screens"),
        .product(name: "InvitePages", package: "Screens"),
        .product(name: "PostOffice", package: "PostOffice"),
      ]),
  ]
)
