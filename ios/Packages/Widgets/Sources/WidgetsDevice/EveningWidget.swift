#if canImport(WidgetKit) && os(iOS)
  import AppIntents
  import Promises
  import SwiftUI
  import WidgetKit
  import WidgetRules
  import WidgetViews
  import WindowEngine

  /// The widget in every size: the Home Screen, StandBy and the Lock Screen.
  public struct EveningWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
      StaticConfiguration(kind: "evening", provider: WidgetProvider()) { moment in
        WidgetPlace(moment: moment)
      }
      .supportedFamilies([
        .systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryCircular,
      ])
      .contentMarginsDisabled()
      .containerBackgroundRemovable(false)
    }
  }

  private struct WidgetPlace: View {
    let moment: WidgetMoment
    @Environment(\.widgetRenderingMode) private var rendering
    @Environment(\.timeZone) private var zone

    @Environment(\.widgetFamily) private var family

    var body: some View {
      // Drawn for another time zone, its times would be wrong: then it's the window alone.
      let card = zone.identifier == moment.zone ? moment.card : WidgetCard()
      Group {
        switch family {
        case .accessoryRectangular: LockRectangle(card)
        case .accessoryCircular:
          LockCircle(card.circle ?? .unknown, voice: card.voice)
        default: face(card)
        }
      }
      .widgetURL(URL(string: "widget:\(card.opens.rawValue)"))
      .containerBackground(for: .widget) { EmptyView() }
    }

    private func face(_ card: WidgetCard) -> some View {
      WidgetFace(
        card,
        WindowFacts(
          window: moment.window, now: moment.date, span: card.span, sky: moment.sky, moves: false),
        oneColor: rendering != .fullColor, compact: family != .systemLarge
      ) { button, face in
        if case .open(let page) = button.tap, let link = URL(string: "widget:\(page)") {
          Link(destination: link) { face }
        } else if button.tap == .sleptBadly {
          Button(intent: BadlyIntent()) { face }.buttonStyle(.plain)
        } else {
          Button(intent: TapIntent(button.tap)) { face }.buttonStyle(.plain)
        }
      }
    }
  }
#endif
