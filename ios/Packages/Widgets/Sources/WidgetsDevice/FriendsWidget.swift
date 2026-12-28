#if canImport(WidgetKit) && os(iOS)
  import Foundation
  import Promises
  import SwiftUI
  import WidgetKit
  import WidgetRules
  import WidgetViews
  import Words

  /// Friends' windows on the Home Screen. It reads what the app left and writes nothing.
  public struct FriendsWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
      AppIntentConfiguration(
        kind: "friends", intent: FriendsChoiceIntent.self, provider: FriendsProvider()
      ) { moment in
        FriendsPlace(moment: moment)
      }
      .configurationDisplayName("Friends")
      .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
      .contentMarginsDisabled()
      .containerBackgroundRemovable(false)
    }
  }

  struct FriendsMoment: TimelineEntry {
    let date: Date
    let card: FriendsCard
    let sky: SkyPlace
  }

  struct FriendsProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> FriendsMoment {
      FriendsMoment(date: Date(), card: FriendsCard(), sky: SkyPlace(of: .current))
    }

    func snapshot(for chosen: FriendsChoiceIntent, in context: Context) async -> FriendsMoment {
      made(chosen, context.family).entries[0]
    }

    func timeline(for chosen: FriendsChoiceIntent, in context: Context) async
      -> Timeline<FriendsMoment>
    {
      let made = made(chosen, context.family)
      return Timeline(entries: made.entries, policy: .after(made.again))
    }

    private func made(_ chosen: FriendsChoiceIntent, _ family: WidgetFamily)
      -> (entries: [FriendsMoment], again: Date)
    {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = .autoupdatingCurrent
      let files = WidgetFiles.read()
      let now = Date()
      let places =
        switch family {
        case .systemSmall: 1
        case .systemLarge: 6
        default: 3
        }
      let inputs = WidgetInputs(answer: files.answer, day: files.day)
      let locked = inputs.status(at: now, in: calendar)?.isLocked ?? false
      let timeline = FriendsTimeline.make(
        WidgetFiles.friends(), places: places,
        chosen: chosen.friend.flatMap { UUID(uuidString: $0.id) }, locked: locked,
        mayLock: inputs.day(at: now, in: calendar)?.friendMayLock, from: now,
        in: calendar, usual: files.day?.usual, words: FriendsWords(name: .current))
      let sky = files.day?.sky ?? SkyPlace(of: .current)
      return (
        timeline.entries.map { FriendsMoment(date: $0.at, card: $0.card, sky: sky) },
        timeline.again
      )
    }
  }

  private struct FriendsPlace: View {
    let moment: FriendsMoment
    @Environment(\.widgetFamily) private var family

    var body: some View {
      FriendsFace(
        moment.card, columns: family == .systemSmall ? nil : 3, at: moment.date, sky: moment.sky
      ) { face in
        if let asking = moment.card.goToBed?.friend.id {
          Button(intent: BedIntent(asking)) { face }.buttonStyle(.plain)
        }
      }
      .widgetURL(URL(string: "widget:\(PageID.friends.rawValue)"))
      .containerBackground(for: .widget) { FriendsGround() }
    }
  }
#endif
