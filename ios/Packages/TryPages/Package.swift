// swift-tools-version: 6.0
import PackageDescription

// For trying pages before there's an app behind them: which made-up moment a name asks for, and
// stand-ins that keep what was done to them. `Next` draws it.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")
let pages = Target.Dependency.product(name: "Pages", package: "Promises")
let alarm = Target.Dependency.product(name: "Alarm", package: "Alarm")
let standIns = Target.Dependency.product(name: "StandIns", package: "Promises")
let day = Target.Dependency.product(name: "TheDay", package: "TheDay")
let shop = Target.Dependency.product(name: "ShopRules", package: "Shop")
let shopPages = Target.Dependency.product(name: "ShopPages", package: "Screens")
let trials = Target.Dependency.product(name: "Trials", package: "Trials")
let settings = Target.Dependency.product(name: "SettingsPages", package: "Screens")
let homePages = Target.Dependency.product(name: "HomePages", package: "Screens")
let friendsPages = Target.Dependency.product(name: "FriendsPages", package: "Screens")
let setup = Target.Dependency.product(name: "SetupPages", package: "Screens")
let tellUs = Target.Dependency.product(name: "TellUsPages", package: "Screens")

let package = Package(
  name: "TryPages",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "TryPages", targets: ["TryPages"])],
  dependencies: [
    .package(path: "../Alarm"), .package(path: "../Promises"), .package(path: "../Screens"),
    .package(path: "../Shop"), .package(path: "../Stage"), .package(path: "../TheDay"),
    .package(path: "../Trials"),
  ],
  targets: [
    .target(
      name: "TryPages",
      dependencies: [alarm, promises, pages, settings, setup, standIns, tellUs, day, shop, trials]),
    .testTarget(
      name: "TryPagesTests",
      dependencies: [
        "TryPages", alarm, promises, pages, standIns, day, shop, shopPages, trials, homePages,
        friendsPages,
        .product(name: "AllPages", package: "Screens"),
        .product(name: "StageRules", package: "Stage"),
      ]
    ),
  ]
)
