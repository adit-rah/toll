import Foundation
import Promises
import SwiftUI
import WidgetRules
import WidgetViews
import Words

/// `new-friends-widget-<how>`: the Friends widget in its three sizes, over made-up friends.
struct FriendsWidgetScene: View {
  private let how: How

  private enum How: String {
    case evening, morning, out, asked, empty
  }

  init?(_ scene: String) {
    guard scene.hasPrefix("friends-widget-"), let how = How(rawValue: String(scene.dropFirst(15)))
    else { return nil }
    self.how = how
  }

  var body: some View {
    VStack(spacing: 12) {
      face(places: 1, columns: nil).frame(width: 158, height: 158)
        .clipShape(.rect(cornerRadius: 24))
      face(places: 3, columns: 3).frame(width: 338, height: 158)
        .clipShape(.rect(cornerRadius: 24))
      face(places: 6, columns: 3).frame(width: 338, height: 354)
        .clipShape(.rect(cornerRadius: 24))
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .preferredColorScheme(.dark)
  }

  private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    return calendar
  }

  private func face(places: Int, columns: Int?) -> some View {
    let hour =
      switch how {
      case .morning: 8
      case .out: 23
      default: 18
      }
    let night = Night(year: 2026, month: 12, day: 23)
    let now = night.date(at: TimeOfDay(hour, 30), in: calendar) ?? .distantPast
    let card = FriendsCard.make(
      note(at: now), places: places, mayLock: DateInterval(start: now, duration: 3600), at: now,
      in: calendar, usual: nil, words: FriendsWords(name: .current))
    return FriendsFace(card, columns: columns, at: now, sky: .toronto) { _ in EmptyView() }
      .background { FriendsGround() }
  }

  private func note(at now: Date) -> FriendsWidgetNote? {
    let looks: [(String, WindowID, WindowLook.Shape, WindowLook.Frame)] = [
      ("Sam", .openSea, .arch, .white), ("Noor", .plainSky, .panes, .night),
      ("Leo", .rooftops, .round, .blue), ("Maya", .plainSky, .plain, .wood),
      ("Theo", .openSea, .arch, .green), ("Iris", .rooftops, .plain, .red),
    ]
    let all = looks.enumerated().map { index, look in
      let (name, window, shape, frame) = look
      return Friend(
        id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(index))), name: name,
        look: WindowLook(window: window, shape: shape, frame: frame),
        timeZone: "America/Toronto", goesOutAt: TimeOfDay(22, 30),
        since: Night(year: 2026, month: 12, day: 1))
    }
    let friends = how == .empty ? [] : all
    let asking = how == .asked ? friends.first?.id : nil
    return FriendsWidgetNote(
      FriendsNow(place: .here, friends: friends, goToBed: [asking].compactMap { $0 }),
      noteUntil: [:],
      goToBedUntil: asking.map { [$0: now.addingTimeInterval(3600)] } ?? [:])
  }
}
