import Foundation
import Look
import Promises
import SwiftUI
import WindowDrawing
import WindowEngine

/// `new-window-<window>-<time>`, `new-window-widgets`, `new-window-more` (the widgets of the six
/// windows that are sold) and `new-window-friends`: windows on a fixed
/// night in December, with a horizon and room for words of its own: a page measures its words, so a
/// window on a page stands a little differently.
struct WindowScene: View {
  private let name: [String]
  private let runs: Bool

  /// `runs`: whether it moves. A render stands still, so two match.
  init?(_ scene: String, runs: Bool = false) {
    self.runs = runs
    name = scene.split(separator: "-").map(String.init)
    guard name.first == "window", name.count >= 2 else { return nil }
  }

  var body: some View {
    switch name[1] {
    // Dark, so the one-color shapes, which are white, can be seen.
    case "widgets": widgets.preferredColorScheme(.dark)
    case "more":
      pairs(["lake", "rain", "train", "snow", "wing", "orbit"]).preferredColorScheme(.dark)
    case "friends": friends.preferredColorScheme(.dark)
    default: page
    }
  }

  private static let sky = SkyPlace(
    city: "Toronto", latitude: 43.7, longitude: -79.4, timeZone: "America/Toronto",
    snowyWinters: false)

  /// The night of 23 December, locked from 11:10 pm to 7:00 am.
  private static func facts(_ window: WindowID, _ time: TimeOfDay) -> WindowFacts? {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: sky.timeZone) ?? .gmt
    let night = Night(year: 2026, month: 12, day: 23)
    guard let now = night.date(at: time, in: calendar),
      let span = night.span(lock: TimeOfDay(23, 10), unlock: TimeOfDay(7, 0), in: calendar)
    else { return nil }
    return WindowFacts(window: window, now: now, span: span, sky: sky, moves: true)
  }

  @ViewBuilder private var page: some View {
    let time = Int(name.count > 2 ? name[2] : "") ?? 2030
    let window = WindowID(rawValue: name[1])
    if let facts = Self.facts(window, TimeOfDay(time / 100, time % 100)) {
      let locked = facts.span?.contains(facts.now) == true
      let morning = !locked && time < 1200
      WindowView(
        facts, horizon: locked ? 424 : morning ? 321 : 270,
        words: [
          CGRect(x: 24, y: 68, width: 160, height: 20),
          CGRect(x: 24, y: 90, width: 200, height: 54),
          CGRect(x: 24, y: 148, width: locked ? 317 : 103, height: 18),
        ], runs: runs
      )
      .ignoresSafeArea()
    }
  }

  @ViewBuilder private var widgets: some View {
    VStack(spacing: 16) {
      pairs(["roofs", "sea", "plain"])
      if let facts = Self.facts(.rooftops, TimeOfDay(23, 40)) {
        WindowView(facts, style: .widget, runs: false)
          .frame(width: 338, height: 158)
          .clipShape(.rect(cornerRadius: 24))
      }
    }
  }

  /// Each window's small widget, in color and in one color.
  private func pairs(_ windows: [String]) -> some View {
    VStack(spacing: 8) {
      ForEach(windows, id: \.self) { window in
        if let facts = Self.facts(WindowID(rawValue: window), TimeOfDay(20, 30)) {
          HStack(spacing: 16) {
            ForEach([Placement.Style.widget, .oneColor], id: \.self) { style in
              WindowView(facts, style: style, runs: false)
                .frame(width: 110, height: 110)
                .clipShape(.rect(cornerRadius: 18))
            }
          }
        }
      }
    }
  }

  @ViewBuilder private var friends: some View {
    let looks: [(WindowLook, FriendWindow.Hour, Bool)] = [
      (.init(window: .rooftops, shape: .panes, frame: .white), .evening, true),
      (.init(window: .openSea, shape: .round, frame: .blue), .evening, false),
      (.init(window: .plainSky, shape: .arch, frame: .wood), .night, false),
      (.init(window: .openSea, shape: .plain, frame: .red), .morning, false),
    ]
    if let facts = Self.facts(.rooftops, TimeOfDay(20, 30)) {
      VStack(spacing: 16) {
        ForEach(looks.indices, id: \.self) { i in
          FriendWindowView(
            FriendWindow(look: looks[i].0, hour: looks[i].1, lightIsOn: looks[i].2),
            now: facts.now, sky: Self.sky
          )
          .frame(width: Metrics.Friend.width, height: Metrics.Friend.height)
        }
      }
    }
  }
}
