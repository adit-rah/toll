// swift-tools-version: 6.0
import PackageDescription

// Every window: a data file, and the engine that turns it into shapes for a moment and a size. The
// engine is plain Swift and tested anywhere; drawing the shapes with SwiftUI is a thin target of its
// own. README.md says how to add a window.
let package = Package(
  name: "Windows",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "WindowEngine", targets: ["WindowEngine"]),
    .library(name: "WindowDrawing", targets: ["WindowDrawing"]),
    .library(name: "WindowsOnPhone", targets: ["WindowsOnPhone"]),
  ],
  dependencies: [
    .package(path: "../Promises")
  ],
  targets: [
    .target(
      name: "WindowEngine",
      dependencies: [.product(name: "Promises", package: "Promises")],
      resources: [.process("Resources")]),
    // The one thing a window asks iPhone: how it's held.
    .target(name: "WindowDevice", dependencies: ["WindowEngine"]),
    .target(
      name: "WindowDrawing",
      dependencies: [
        "WindowDevice", "WindowEngine", .product(name: "Promises", package: "Promises"),
      ]),
    // Makes a picture or a film of a window to share.
    .target(
      name: "WindowsOnPhone",
      dependencies: [
        "WindowEngine", "WindowDrawing", .product(name: "Promises", package: "Promises"),
      ]),
    .testTarget(
      name: "WindowEngineTests",
      dependencies: [
        "WindowEngine",
        .product(name: "Promises", package: "Promises"),
        .product(name: "StandIns", package: "Promises"),
      ],
      resources: [.copy("Fixtures")]),
  ]
)
