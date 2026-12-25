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
    // The file of entries and facts about the phone.
    .library(name: "PhoneTestSharedDevice", targets: ["PhoneTestSharedDevice"]),
  ],
  dependencies: [
    // The lock as everyone else sees it: the pages send it the screens' own commands.
    .package(path: "../Promises")
  ],
  targets: [
    .target(name: "PhoneTest"),
    .target(name: "PhoneTestSharedDevice", dependencies: ["PhoneTest"]),
    .target(
      name: "PhoneTestDevice",
      dependencies: [
        "PhoneTest", "PhoneTestSharedDevice", .product(name: "Promises", package: "Promises"),
      ]),
    .executableTarget(name: "phone-test-answers", dependencies: ["PhoneTest"]),
    .testTarget(name: "PhoneTestTests", dependencies: ["PhoneTest"]),
  ]
)
