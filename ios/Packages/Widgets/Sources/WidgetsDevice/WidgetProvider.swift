#if canImport(WidgetKit) && os(iOS)
  import Foundation
  import Messages
  import Promises
  import WidgetKit
  import WidgetRules
  import Words

  struct WidgetMoment: TimelineEntry {
    let date: Date
    let card: WidgetCard
    let window: WindowID
    let sky: SkyPlace
    /// The time zone it was drawn for.
    let zone: String
  }

  extension WidgetFamily {
    var size: WidgetSize {
      switch self {
      case .systemSmall: .small
      case .systemLarge: .large
      case .accessoryRectangular: .lockRectangle
      case .accessoryCircular: .lockCircle
      default: .wide
      }
    }
  }

  /// Draws ahead what will be true, as far as that can be known. The context is named in full: the
  /// messages have a `Context` of their own.
  struct WidgetProvider: TimelineProvider {
    func placeholder(in context: TimelineProviderContext) -> WidgetMoment {
      moment(at: Date(), WidgetCard(), day: nil, in: calendar)
    }

    func getSnapshot(
      in context: TimelineProviderContext, completion: @escaping @Sendable (WidgetMoment) -> Void
    ) {
      let made = make(context.family.size)
      completion(made.entries[0])
    }

    func getTimeline(
      in context: TimelineProviderContext,
      completion: @escaping @Sendable (Timeline<WidgetMoment>) -> Void
    ) {
      let made = make(context.family.size)
      completion(Timeline(entries: made.entries, policy: .after(made.again)))
    }

    /// Nights are counted on the Gregorian calendar, whatever the phone shows.
    private var calendar: Calendar {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = .autoupdatingCurrent
      return calendar
    }

    private func make(_ size: WidgetSize) -> (entries: [WidgetMoment], again: Date) {
      let now = Date()
      let calendar = calendar
      let files = WidgetFiles.read()
      let messages = Messenger(
        appName: AppName.current.text, plan: DayPlan(files.day, calendar: calendar, size: size),
        history: files.history, calendar: { calendar })
      let timeline = WidgetTimeline.make(
        from: now, in: calendar, WidgetInputs(answer: files.answer, day: files.day), messages,
        size: size)
      return (
        timeline.entries.map { moment(at: $0.at, $0.card, day: files.day, in: calendar) },
        timeline.again
      )
    }

    private func moment(at date: Date, _ card: WidgetCard, day: WidgetDay?, in calendar: Calendar)
      -> WidgetMoment
    {
      WidgetMoment(
        date: date, card: card, window: day?.window ?? .rooftops,
        sky: day?.sky ?? SkyPlace(of: calendar.timeZone), zone: calendar.timeZone.identifier)
    }
  }
#endif
