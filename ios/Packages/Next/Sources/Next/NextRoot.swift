import NextDevice
import PhoneTestDevice
import RunningApp
import Stage
import SwiftUI
import TryPages

/// What a render asks for: a picture of something that can be tried (docs/renders.md).
public struct NextRoot: View {
  let scene: String
  let clock: @Sendable () -> Date
  let timeZone = "America/Toronto"
  let now: @Sendable () -> Date = { Date(timeIntervalSince1970: 1_798_068_000) }

  /// What a render opens on: `new-<what>`, such as `new-list`. It stands still on an evening in
  /// December, so two renders match, without the real lock. Nil when the launch didn't ask.
  /// `clock` is the phone's, for the pages that are filmed as they go on.
  public init?(arguments: [String], clock: @escaping @Sendable () -> Date) {
    self.clock = clock
    guard let flag = arguments.firstIndex(of: "-TollDemo"), arguments.indices.contains(flag + 1),
      arguments[flag + 1].hasPrefix("new-")
    else { return nil }
    scene = String(arguments[flag + 1].dropFirst(4))
  }

  private var tries: TryList { TryList(timeZone: timeZone, now: now, lock: nil) }

  public var body: some View {
    if scene == "walk" {
      RenderWalk { page($0) }
    } else {
      page(scene)
    }
  }

  @ViewBuilder private func page(_ scene: String) -> some View {
    switch scene {
    case "list": tries.developersListening()
    case "lock": NavigationStack { LockTrial(timeZone: timeZone, now: now) }
    case "developers":
      DeveloperPage(
        host: TrialHost(StandInApp(Scenario(page: .tonight), clock: now)), tries: tries)
    case "type": TypeSample()
    case let other where other.hasPrefix("phone-test"): PhoneTestRoot(scene: other)
    case let other where other.hasPrefix("page-"):
      if let scenario = Scenario(other) {
        PageTrial(scenario, clock: now, runs: false)
      } else {
        Text("No such scenario: \(other)")
      }
    // To film what lives in a view: the page goes on from its hour instead of standing still.
    case let other where other.hasPrefix("runs-page-"):
      if let scenario = Scenario(String(other.dropFirst(5))) {
        PageTrial(scenario, clock: clock)
      } else {
        Text("No such scenario: \(other)")
      }
    case let other:
      if let friends = FriendsWidgetScene(other) {
        friends
      } else if let widget = WidgetScene(other) {
        widget
      } else if let friends = FriendsScene(other) {
        friends
      } else if let window = WindowScene(other) {
        window
      } else {
        Text(other)
      }
    }
  }
}
