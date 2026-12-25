// swift-tools-version: 6.0
import PackageDescription

// A build to throw away: one page for each thing only a real iPhone can answer (README.md). The rules
// that judge the answers are in PhoneTest and tested on Linux. The other targets talk to iPhone.
let package = Package(
  name: "PhoneTest",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    // The pages, for the app.
    .library(name: "PhoneTestDevice", targets: ["PhoneTestDevice"]),
    // What the lock's extensions load. Kept small: the monitor has about 6 MB.
    .library(name: "PhoneTestSharedDevice", targets: ["PhoneTestSharedDevice"]),
    // The widget, for a widget extension.
    .library(name: "PhoneTestWidgetDevice", targets: ["PhoneTestWidgetDevice"]),
  ],
  targets: [
    .target(name: "PhoneTest"),
    .target(name: "PhoneTestSharedDevice", dependencies: ["PhoneTest"]),
    .target(name: "PhoneTestWidgetDevice", dependencies: ["PhoneTest", "PhoneTestSharedDevice"]),
    .target(
      name: "PhoneTestDevice",
      dependencies: ["PhoneTest", "PhoneTestSharedDevice"]),
    .executableTarget(name: "phone-test-answers", dependencies: ["PhoneTest"]),
    .testTarget(name: "PhoneTestTests", dependencies: ["PhoneTest"]),
  ]
)
