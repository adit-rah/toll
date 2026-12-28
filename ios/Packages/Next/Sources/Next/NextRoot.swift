import NextDevice
import PhoneTestDevice
import SwiftUI
import TryPages

/// The app. It opens on the list of what can be tried. A part adds its row to `TryList` when there's
/// something of it to see.
public struct NextRoot: View {
  let scene: String?
  let timeZone: String
  let now: @Sendable () -> Date
  let lock: AnyView?
  let stuck: StuckPage?

  /// What's shown while the app can't read what it needs, and what it calls for "Try again".
  public typealias StuckPage = (_ tryAgain: @escaping () -> Void) -> AnyView

  /// `lock` is the page to try the lock on. Only the app loads the lock, so it brings the page, and
  /// the one for when the app is stuck, whose "It's urgent" needs it.
  public init(
    timeZone: String, now: @escaping @Sendable () -> Date, lock: AnyView?, stuck: StuckPage?
  ) {
    scene = nil
    self.timeZone = timeZone
    self.now = now
    self.lock = lock
    self.stuck = stuck
  }

  /// What a render opens on: `new-<what>`, such as `new-list` (docs/renders.md). It stands still on
  /// an evening in December, so two renders match, without the real lock. Nil when the launch didn't ask.
  public init?(arguments: [String]) {
    guard let flag = arguments.firstIndex(of: "-TollDemo"), arguments.indices.contains(flag + 1),
      arguments[flag + 1].hasPrefix("new-")
    else { return nil }
    scene = String(arguments[flag + 1].dropFirst(4))
    timeZone = "America/Toronto"
    now = { Date(timeIntervalSince1970: 1_798_068_000) }
    lock = nil
    stuck = nil
  }

  @Environment(\.scenePhase) private var phase

  public var body: some View {
    content.onChange(of: phase) { _, phase in
      if phase == .active, scene == nil { Task { await NextLaunch.parts() } }
    }
  }

  private var tries: TryList { TryList(timeZone: timeZone, now: now, lock: lock) }

  @ViewBuilder private var content: some View {
    if scene == "walk" {
      RenderWalk { page($0) }
    } else {
      page(scene)
    }
  }

  @ViewBuilder private func page(_ scene: String?) -> some View {
    switch scene {
    case nil:
      RealPages(now: now, tries: tries, stuck: stuck).phoneTestListening(NextLaunch.testParts)
    case "list": tries.phoneTestListening(NextLaunch.testParts)
    case "lock": NavigationStack { LockTrial(timeZone: timeZone, now: now) }
    case "developers":
      DeveloperPage(
        host: TrialHost(StandInApp(Scenario(page: .tonight), clock: now)), tries: tries)
    case "type": TypeSample()
    case let other? where other.hasPrefix("phone-test"): PhoneTestRoot(scene: other)
    case let other? where other.hasPrefix("page-"):
      if let scenario = Scenario(other) {
        PageTrial(scenario, clock: now, runs: false)
      } else {
        Text("No such scenario: \(other)")
      }
    case let other?:
      if let friends = FriendsWidgetScene(other) {
        friends
      } else if let widget = WidgetScene(other) {
        widget
      } else if let friends = FriendsScene(other) {
        friends
      } else if let window = WindowScene(other) {
        window
      } else if let demo = DemoScene(rawValue: other) {
        PagesDemo(scene: demo)
      } else {
        Text(other)
      }
    }
  }
}
