import Foundation
import Pages
import Promises
import ScreenCheck
import StageRules
import Testing

@testable import AllPages

@Suite struct AllPagesTests {
  /// Pages other features open that nobody has built yet: the `later` lines in Features/. They only
  /// get fewer, and a store build needs none.
  static let notYet: Set<String> = {
    let folder = URL(filePath: #filePath).appending(path: "../../../Features").standardized
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path())) ?? []
    let lines = names.flatMap { name in
      let text = try? String(contentsOf: folder.appending(path: name), encoding: .utf8)
      return (text ?? "").split(separator: "\n")
    }
    return Set(lines.filter { $0.hasPrefix("later ") }.map { String($0.dropFirst(6)) })
  }()

  @Test func noTwoFeaturesDrawTheSamePage() {
    let pages = AllPages.features.flatMap { $0.pages }
    #expect(Set(pages).count == pages.count)
  }

  /// Every feature in the app, whether or not its own tests thought of it. Side by side, since there
  /// will be many.
  @Test func nothingIsWrongOnAnyPageAndEveryDoorOpens() async {
    let opens = await withTaskGroup(of: Set<PageID>.self) { group in
      for feature in AllPages.features {
        group.addTask {
          let (faults, doors) = Self.walk(feature)
          #expect(faults == [], "\(feature)")
          return doors
        }
      }
      return await group.reduce(into: Set<PageID>()) { $0.formUnion($1) }
    }
    let built = Set(AllPages.features.flatMap { $0.pages })
    #expect(Set(opens.subtracting(built).map(\.rawValue)) == Self.notYet)
  }

  @Test("Nothing someone needs is only in a top corner")
  func aThumbReachesIt() {
    for feature in AllPages.features { #expect(Self.outOfReach(feature) == [], "\(feature)") }
  }

  @Test("No heading is parted from what it heads")
  func headingsStay() {
    for feature in AllPages.features { #expect(Self.parted(feature) == [], "\(feature)") }
  }

  /// Pages where a heading is left at the top while what follows it sits at the foot.
  private static func parted<F: Feature>(_ feature: F.Type) -> Set<String> {
    var found: Set<String> = []
    for now in Moments.all {
      for id in F.pages {
        let page = F.page(id, F.start(id, now), now)
        for text in [TextSize.large, .accessibility5] {
          for light in [LightLevel.lists, .locked] {
            let arranged = Arrangement.of(page, light, text)
            if arranged.top.last?.kind == .heading, !arranged.anchored.isEmpty {
              found.insert(id.rawValue)
            }
          }
        }
      }
    }
    return found
  }

  private static func outOfReach<F: Feature>(_ feature: F.Type) -> Set<String> {
    var found: Set<String> = []
    for now in Moments.all {
      for id in F.pages {
        let page = F.page(id, F.start(id, now), now)
        found.formUnion(Reach.onlyAtTheTop(page).map { "\(id.rawValue): \($0)" })
      }
    }
    return found
  }

  private static func walk<F: Feature>(_ feature: F.Type) -> (faults: [String], opens: Set<PageID>)
  {
    let robot = Robot(feature)
    return (robot.faults.sorted(), robot.opens)
  }
}
