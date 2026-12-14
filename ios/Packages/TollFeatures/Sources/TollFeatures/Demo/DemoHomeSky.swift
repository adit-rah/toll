#if DEBUG
  import Foundation
  import SwiftUI
  import TollCore

  /// Tonight's sky (D144): `home-sky-<nights>-<light>`, the nights lit and the hour's light. The
  /// night's light is rendered locked, as Tonight is at 11:40 pm; from 7 nights on the free nights
  /// are over and bought.
  extension DemoScenario {
    var homeSky: (nights: Int, light: TonightSky.Light)? {
      let parts = rawValue.split(separator: "-")
      guard parts.count == 4, parts[0] == "home", parts[1] == "sky",
        let nights = Int(parts[2]), let light = TonightSky.Light(rawValue: String(parts[3]))
      else { return nil }
      return (nights: nights, light: light)
    }

    /// The clock each light is rendered at: 1 pm, 7:55 pm, 11:40 pm, 5:40 am.
    var homeSkyTime: (hour: Int, minute: Int)? {
      switch homeSky?.light {
      case .day: (hour: 13, minute: 0)
      case .evening: (hour: 19, minute: 55)
      case .night: (hour: 23, minute: 40)
      case .morning: (hour: 5, minute: 40)
      case nil: nil
      }
    }
  }

  /// The demo's pull past the top (D154): held at 160 pt for stills, or pulled and let go like a
  /// finger, 60 times a second, again and again, for films the runner can't drive with a gesture.
  struct DemoPull: ViewModifier {
    let pulled: Bool
    let pulling: Bool
    @State private var pull: CGFloat = 0

    func body(content: Content) -> some View {
      content
        .environment(\.skyDemoPull, pulled ? 160 : pull)
        .task {
          guard pulling else { return }
          try? await Task.sleep(for: .seconds(2))
          // Over and over, so a film started whenever the screen settles still catches it.
          while !Task.isCancelled {
            // Down over 1.5 s, slowing as a rubber band does; held; let go over 0.5 s.
            for step in 0...90 {
              let t = Double(step) / 90
              pull = 170 * (1 - (1 - t) * (1 - t))
              try? await Task.sleep(for: .milliseconds(16))
            }
            try? await Task.sleep(for: .milliseconds(600))
            for step in 0...30 {
              let t = Double(step) / 30
              pull = 170 * (1 - t) * (1 - t)
              try? await Task.sleep(for: .milliseconds(16))
            }
            try? await Task.sleep(for: .seconds(1))
          }
        }
    }
  }
#endif
