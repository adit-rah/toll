// swift-tools-version: 6.0
import PackageDescription

// Sealed notes between friends' phones. The only package that may talk to a server.
//
// The app uses Apple's CryptoKit and nothing else. Linux has no CryptoKit, so to run the tests there the
// same calls come from swift-crypto, Apple's copy of them. It's added only when the manifest is read
// on Linux: a Mac, Xcode and every build of the app never see it, so no code of anyone's ships.
var dependencies: [Package.Dependency] = [.package(path: "../Promises")]
var crypto: [Target.Dependency] = []
#if os(Linux)
  dependencies.append(.package(url: "https://github.com/apple/swift-crypto.git", exact: "3.15.1"))
  crypto = [.product(name: "Crypto", package: "swift-crypto")]
#endif
let promises = Target.Dependency.product(name: "Promises", package: "Promises")

let package = Package(
  name: "PostOffice",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "Sealing", targets: ["Sealing"]),
    .library(name: "PostOffice", targets: ["PostOffice"]),
    .library(name: "PostOfficeDevice", targets: ["PostOfficeDevice"]),
  ],
  dependencies: dependencies,
  targets: [
    .target(name: "Sealing", dependencies: [promises] + crypto),
    .target(name: "PostOffice", dependencies: ["Sealing", promises] + crypto),
    .target(name: "PostOfficeDevice", dependencies: ["PostOffice"]),
    .testTarget(name: "SealingTests", dependencies: ["Sealing", promises] + crypto),
    .testTarget(
      name: "PostOfficeTests",
      dependencies: [
        "PostOffice", "Sealing", promises, .product(name: "StandIns", package: "Promises"),
      ] + crypto),
  ]
)
