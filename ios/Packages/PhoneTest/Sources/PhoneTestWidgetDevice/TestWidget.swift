#if os(iOS)
  import AppIntents
  import Foundation
  import PhoneTest
  import PhoneTestSharedDevice
  import SwiftUI
  import WidgetKit

  struct TestWidgetEntry: TimelineEntry {
    var date: Date
    var taps: Int
  }

  struct TestWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> TestWidgetEntry {
      TestWidgetEntry(date: .now, taps: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (TestWidgetEntry) -> Void) {
      completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TestWidgetEntry>) -> Void)
    {
      if let tapped = Journal.kept(Date.self, as: "refresh") {
        Journal.add("refresh.drawn", ["after": "\(Int(Date().timeIntervalSince(tapped)))"])
        Journal.keep(Date?.none, as: "refresh")
      }
      completion(Timeline(entries: [entry()], policy: .never))
    }

    private func entry() -> TestWidgetEntry {
      TestWidgetEntry(date: .now, taps: Journal.entries().count { $0.kind == "widget.tap" })
    }
  }

  /// A widget extension's whole body: `PhoneTestWidget()` in its `WidgetBundle`.
  public struct PhoneTestWidget: Widget {
    public init() {}

    public var body: some WidgetConfiguration {
      StaticConfiguration(kind: "phone-test", provider: TestWidgetProvider()) { entry in
        VStack {
          Text("\(entry.taps) taps")
          Button("Lock now", intent: LockFromWidget())
        }
        .containerBackground(.background, for: .widget)
      }
      .configurationDisplayName("Phone test")
      .description("One button that locks the test apps.")
      .supportedFamilies([.systemSmall])
    }
  }
#endif
