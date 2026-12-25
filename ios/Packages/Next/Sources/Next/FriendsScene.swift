import Foundation
import Promises
import SwiftUI
import WidgetRules
import WidgetViews
import Words

/// `new-friends-widget`: the Friends widget wide in the evening, with a light out, asking for bed and
/// empty, and the small one. `new-friends-widget-large` is the large one and the morning.
struct FriendsScene: View {
  private let isLarge: Bool

  init?(_ scene: String) {
    guard scene == "friends-widget" || scene == "friends-widget-large" else { return nil }
    isLarge = scene == "friends-widget-large"
  }

  var body: some View {
    VStack(spacing: 8) {
      if isLarge {
        face(at: 20, 0, columns: 3, places: 6).frame(width: 338, height: 354)
          .modifier(Corners())
        face(at: 7, 30, columns: 3, places: 3).frame(width: 338, height: 158)
          .modifier(Corners())
      } else {
        face(at: 20, 0, columns: 3, places: 3).frame(width: 338, height: 158)
          .modifier(Corners())
        face(at: 22, 40, columns: 3, places: 3).frame(width: 338, height: 158)
          .modifier(Corners())
        face(at: 23, 10, columns: 3, places: 3, asks: true).frame(width: 338, height: 158)
          .modifier(Corners())
        face(at: 20, 0, columns: 3, places: 3, nobody: true).frame(width: 338, height: 158)
          .modifier(Corners())
        face(at: 20, 0, columns: nil, places: 1).frame(width: 158, height: 158)
          .modifier(Corners())
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .preferredColorScheme(.dark)
  }

  private struct Corners: ViewModifier {
    func body(content: Content) -> some View {
      content.background(FriendsGround()).clipShape(.rect(cornerRadius: 24))
    }
  }

  private func face(
    at hour: Int, _ minute: Int, columns: Int?, places: Int, asks: Bool = false,
    nobody: Bool = false
  ) -> some View {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    let night = Night(year: 2026, month: 10, day: 12)
    let now = night.date(at: TimeOfDay(hour, minute), in: calendar) ?? .distantPast
    let card = FriendsCard.make(
      nobody ? nil : Self.note(asks: asks, until: now.addingTimeInterval(3600)), places: places,
      mayLock: DateInterval(start: now, duration: 3600), at: now, in: calendar, usual: nil,
      words: FriendsWords(name: .current))
    return FriendsFace(card, columns: columns, at: now, sky: .toronto) { $0 }
  }

  private static func note(asks: Bool, until: Date) -> FriendsWidgetNote? {
    let looks: [(String, WindowID, WindowLook.Shape, WindowLook.Frame)] = [
      ("Sam", .openSea, .arch, .white), ("Noor", .rooftops, .panes, .night),
      ("Leo", .openSea, .round, .blue), ("Maya", .plainSky, .plain, .wood),
      ("Theo", .rooftops, .arch, .green), ("Iris", .plainSky, .plain, .red),
    ]
    let friends = looks.enumerated().map { index, look in
      Friend(
        id: UUID(uuid: (UInt8(index), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)), name: look.0,
        look: WindowLook(window: look.1, shape: look.2, frame: look.3), timeZone: nil,
        goesOutAt: index == 0 ? TimeOfDay(22, 30) : index == 1 ? TimeOfDay(19, 30) : nil,
        since: Night(year: 2026, month: 10, day: 1))
    }
    let asking = asks ? [friends[0].id] : []
    return FriendsWidgetNote(
      FriendsNow(place: .here, friends: friends, goToBed: asking), noteUntil: [:],
      goToBedUntil: Dictionary(uniqueKeysWithValues: asking.map { ($0, until) }))
  }
}
