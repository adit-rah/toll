import Promises
import ScreenCheck
import Testing

@testable import AllPages

@Suite struct AllPagesTests {
  /// Pages other features open that nobody has built yet. It only gets shorter, and a store build
  /// needs it empty.
  static let notYet: Set<String> = [
    "other-ways",
    "only-at-home",
    "daytime-lock-new",
    "cant-sleep",
    "free-time",
    "tasks",
    "tell-us",
    "unlock",
    "unlocked",
    "why-lastCoffee",
    "your-plan",
    "friend-settings",
    "hard-time",
    "just-the-lock",
    "new-baby",
    "privacy",
    "ramadan",
    "setup-times",
    "shifts",
    "something-big",
    "terms",
    "voice-names",
    "windows",
  ]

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

  private static func walk<F: Feature>(_ feature: F.Type) -> (faults: [String], opens: Set<PageID>)
  {
    let robot = Robot(feature)
    return (robot.faults.sorted(), robot.opens)
  }
}
