import SwiftUI
import TollCore
import TollLockScreen
import TollUI
import WidgetKit

/// "Apps lock at 10:00 pm", "Apps open at 7:15 am": Tonight's state on the Lock Screen, worked out
/// ahead from the saved state (`LockScreenTimeline`), so it changes on time with Dusk closed.
struct TonightWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: LockScreenTimeline.widgetKind, provider: TonightProvider()) { entry in
      TonightWidgetView(entry: entry)
    }
    .configurationDisplayName(Copy.LockScreen.widgetName)
    .description(Copy.LockScreen.widgetDescription)
    .supportedFamilies([.accessoryRectangular, .accessoryInline])
  }
}

struct TonightEntry: TimelineEntry {
  let date: Date
  let line: LockScreenLine
}

/// Read only, as the block screen reads: the file as it lies when coordination is refused, and
/// nothing claimed when it can't be opened (before the first unlock after a restart).
struct TonightProvider: TimelineProvider {
  func placeholder(in context: Context) -> TonightEntry {
    TonightEntry(date: Date(), line: .unread)
  }

  func getSnapshot(in context: Context, completion: @escaping (TonightEntry) -> Void) {
    let timeline = Self.timeline()
    completion(timeline.entries.first ?? placeholder(in: context))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<TonightEntry>) -> Void) {
    let timeline = Self.timeline()
    completion(Timeline(entries: timeline.entries, policy: .after(timeline.reloadAt)))
  }

  private static func timeline() -> (entries: [TonightEntry], reloadAt: Date) {
    let worked = LockScreenTimeline(
      DuskStore().loadIfReadable(), now: Date(), calendar: .current)
    return (worked.entries.map { TonightEntry(date: $0.date, line: $0.line) }, worked.reloadAt)
  }
}

struct TonightWidgetView: View {
  let entry: TonightEntry
  @Environment(\.widgetFamily) private var family

  var body: some View {
    LockScreenLineView(line: entry.line, shape: family == .accessoryInline ? .inline : .rectangular)
      .containerBackground(for: .widget) { Color.clear }
  }
}
