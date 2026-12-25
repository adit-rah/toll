// swift-tools-version: 6.0
import PackageDescription

// What the calendar says about a night: two times. The rules are Foundation only and keep nothing;
// CalendarDaysDevice asks iPhone, which only the app loads.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")

let package = Package(
  name: "CalendarDays",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "CalendarDays", targets: ["CalendarDays"]),
    .library(name: "CalendarDaysDevice", targets: ["CalendarDaysDevice"]),
  ],
  dependencies: [.package(path: "../Promises")],
  targets: [
    .target(name: "CalendarDays", dependencies: [promises]),
    .target(name: "CalendarDaysDevice", dependencies: ["CalendarDays"]),
    .testTarget(name: "CalendarDaysTests", dependencies: ["CalendarDays", promises]),
  ]
)
