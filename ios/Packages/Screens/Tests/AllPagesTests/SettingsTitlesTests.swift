import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import AllPages

/// A page is called what the line on Settings that opens it says.
@Suite struct SettingsTitlesTests {
  /// Titled otherwise: the page asks its question, or is named for all that's on it. The list only
  /// gets shorter.
  private static let ownTitle: Set<String> = [
    "times", "alarm", "free-time", "changed", "pause", "window", "friends", "just-lock",
  ]

  private static func title<F: Feature>(_ feature: F.Type, _ id: PageID, _ now: Snapshot) -> String?
  {
    F.pages.contains(id) ? F.page(id, F.start(id, now), now).title?.text : nil
  }

  @Test func everyRowOnSettingsOpensAPageCalledAsItSays() {
    let now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
    var rows: [Row] = []
    var taps: [String: [PageStep]] = [:]
    for feature in AllPages.features where feature.pages.contains(.init("settings")) {
      func read<F: Feature>(_ feature: F.Type) {
        var state = F.start(.init("settings"), now)
        for part in F.page(.init("settings"), state, now).parts {
          guard case .rows(let some) = part else { continue }
          rows += some
          for row in some {
            taps[row.id] = F.tap(.tap(row.id), on: .init("settings"), &state, now)
          }
        }
      }
      read(feature)
    }
    #expect(!rows.isEmpty)
    var otherwise: [String] = []
    for row in rows {
      guard case .go(let id)? = taps[row.id]?.last else {
        Issue.record("\(row.id) opens nothing")
        continue
      }
      let title = AllPages.features.lazy.compactMap { Self.title($0, id, now) }.first
      if title != row.name.text {
        otherwise.append("\(row.id): \(row.name.text) -> \(title ?? "none")")
      }
    }
    #expect(Set(otherwise.map { String($0.prefix { $0 != ":" }) }) == Self.ownTitle, "\(otherwise)")
  }
}
