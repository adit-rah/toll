// swift-tools-version: 6.0
import PackageDescription

// What the calendar says about a night and a week, as times. The rules are Foundation only and keep
// nothing; iPhone's calendar is read by TheDayDevice.
let promises = Target.Dependency.product(name: "Promises", package: "Promises")

let package = Package(
  name: "CalendarDays",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "CalendarDays", targets: ["CalendarDays"]),
  ],
  dependencies: [.package(path: "../Promises")],
  targets: [
    .target(name: "CalendarDays", dependencies: [promises]),
    .testTarget(name: "CalendarDaysTests", dependencies: ["CalendarDays", promises]),
  ]
)
