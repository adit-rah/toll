// swift-tools-version: 6.0
import PackageDescription

// What someone says, as words, worked out on the iPhone. Nothing is recorded or sent. It's apart from
// the voice that reads aloud, and neither knows of the other.
let package = Package(
  name: "Dictation",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [.library(name: "Dictation", targets: ["Dictation"])],
  targets: [
    .target(name: "Dictation"),
    .testTarget(name: "DictationTests", dependencies: ["Dictation"]),
  ]
)
