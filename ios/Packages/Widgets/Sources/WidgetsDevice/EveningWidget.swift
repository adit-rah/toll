#if canImport(WidgetKit) && os(iOS)
  import AppIntents
  import Promises
  import SwiftUI
  import WidgetKit
  import WidgetRules
  import WidgetViews
  import WindowEngine

  /// The Home Screen widget, wide and large.
  public struct EveningWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
      StaticConfiguration(kind: "evening", provider: WidgetProvider()) { moment in
        WidgetPlace(moment: moment)
      }
      .supportedFamilies([.systemMedium, .systemLarge])
      .contentMarginsDisabled()
      .containerBackgroundRemovable(false)
    }
  }

  private struct WidgetPlace: View {
    let moment: WidgetMoment
    @Environment(\.widgetRenderingMode) private var rendering
    @Environment(\.timeZone) private var zone

    var body: some View {
      // Drawn for another time zone, its times would be wrong: then it's the window alone.
      let card = zone.identifier == moment.zone ? moment.card : WidgetCard()
      WidgetFace(
        card,
        WindowFacts(
          window: moment.window, now: moment.date, span: card.span, sky: moment.sky, moves: false),
        oneColor: rendering != .fullColor
      ) { button, face in
        if case .open(let page) = button.tap, let link = URL(string: "widget:\(page)") {
          Link(destination: link) { face }
        } else {
          Button(intent: TapIntent(button.tap)) { face }.buttonStyle(.plain)
        }
      }
      .widgetURL(URL(string: "widget:\(card.opens.rawValue)"))
      .containerBackground(for: .widget) { EmptyView() }
    }
  }
#endif
