// swift-tools-version: 6.0
import Foundation
import PackageDescription

// Every page of the app, as data: what it says and what each tap does. No SwiftUI, no files, no clock,
// so a whole flow is tested on Linux at any hour of any night. The stage draws them.
//
// A new feature edits nothing that's here. `Plan` is Sources/PlanPages, Tests/PlanPagesTests and the
// file Features/Plan, one thing a line. Then `ios/scripts/write-found.sh`, which lists it in the app:
//
//   feature YourPlan             a type of the feature, listed in the app
//   needs PlanEngine/PlanEngine  what its pages load, as package/product, or another feature's pages
//   tests Lock/LockRules         what only its tests load
//   library                      something outside this package loads its pages
//   suite <Name> <loads …>       one more test target, Tests/<Name>
//   later your-plan              a page it opens that nobody has built
struct Part {
  let name: String
  let lines: [[String]]
  func all(_ key: String) -> [String] {
    lines.filter { $0[0] == key }.compactMap { $0.dropFirst().first }
  }
}

let folder = "\(Context.packageDirectory)/Features"
let parts = try FileManager.default.contentsOfDirectory(atPath: folder).sorted()
  .filter { !$0.hasPrefix(".") }
  .map { name in
    let text = try String(contentsOfFile: "\(folder)/\(name)", encoding: .utf8)
    return Part(
      name: name,
      lines: text.split(separator: "\n").map { $0.split(separator: " ").map(String.init) }
        .filter { !$0.isEmpty })
  }

func load(_ what: String) -> Target.Dependency {
  let names = what.split(separator: "/").map(String.init)
  return names.count == 1 ? .byName(name: what) : .product(name: names[1], package: names[0])
}

extension [String] {
  func uniqued() -> [String] { Set(self).sorted() }
}

let pages = ["Promises/Promises", "Promises/Pages", "Look/Words"].map(load)
let testing = ["ScreenCheck", "Promises/StandIns", "Stage/StageRules"].map(load)
let suites = parts.flatMap { $0.lines.filter { $0[0] == "suite" } }
let loaded =
  parts.flatMap { $0.all("needs") + $0.all("tests") } + suites.flatMap { $0.dropFirst(2) }
let packages = Set(
  ["Look", "Messages", "Promises", "Proof", "Stage"]
    + loaded.filter { $0.contains("/") }.map { String($0.prefix { $0 != "/" }) })

let package = Package(
  name: "Screens",
  platforms: [.iOS("26.5"), .macOS(.v15)],
  products: [
    .library(name: "AllPages", targets: ["AllPages"]),
    // For tests only, in other packages too.
    .library(name: "ScreenCheck", targets: ["ScreenCheck"]),
  ]
    + parts.filter { $0.lines.contains(["library"]) }.map {
      .library(name: "\($0.name)Pages", targets: ["\($0.name)Pages"])
    },
  dependencies: packages.sorted().map { .package(path: "../\($0)") },
  targets: parts.flatMap { part -> [Target] in
    let own = part.all("needs").map(load)
    return [
      .target(name: "\(part.name)Pages", dependencies: pages + own),
      .testTarget(
        name: "\(part.name)PagesTests",
        dependencies: [.byName(name: "\(part.name)Pages")] + pages + testing + own
          + part.all("tests").map(load)),
    ]
  }
    + suites.map {
      .testTarget(name: $0[1], dependencies: $0.dropFirst(2).map(load) + pages + testing)
    }
    + [
      .target(
        name: "AllPages",
        dependencies: parts.map { .byName(name: "\($0.name)Pages") }
          + ["Promises/Promises", "Promises/Pages", "Stage/StageRules"].map(load)),
      // For tests only: it taps everything on every page.
      .target(
        name: "ScreenCheck",
        dependencies: ["Promises/Promises", "Promises/Pages", "Proof/Proof"].map(load)),
      .testTarget(
        name: "AllPagesTests",
        dependencies: ["AllPages"] + pages + testing),
      // Walks the whole app from the ways into it.
      .testTarget(
        name: "WaysInTests",
        dependencies: parts.map { .byName(name: "\($0.name)Pages") }
          + ["AllPages", load("Look/Look"), load("Messages/Messages"), load("Proof/Proof")] + pages
          + testing
          + loaded.filter { $0.contains("/") }.sorted().uniqued().map(load)),
    ]
)
