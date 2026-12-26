#if canImport(WidgetKit) && os(iOS)
  import Foundation
  import Messages
  import Promises
  import UIKit
  import WidgetKit
  import WidgetRules
  import Words

  /// The app's side of a widget's buttons. The app says at launch how a command is carried out.
  @MainActor
  public enum WidgetButtons {
    /// Carries out a command and says what came of it.
    public typealias Send = @Sendable (AppCommand, Date) async -> Tapper.Done

    private static let tapper = Tapper()
    private static var send: Send?
    private static var hasBeenInFront = false

    public static func handle(_ send: @escaping Send) {
      self.send = send
      _ = NotificationCenter.default.addObserver(
        forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
      ) { _ in
        MainActor.assumeIsolated { hasBeenInFront = true }
      }
    }

    /// A page asked for from outside the app, until the pages are there to open it.
    private static var asked: PageID?
    public static let opening = Notification.Name("widget.open")

    public static func open(_ page: PageID) {
      asked = page
      NotificationCenter.default.post(name: opening, object: nil)
    }

    public static func takeAsked() -> PageID? {
      defer { asked = nil }
      return asked
    }

    /// Siri, Shortcuts, Control Center and the rest. What comes back is what may be said, and nil
    /// when the lock couldn't be asked.
    static func lock(from doorway: Doorway) async -> String? {
      guard let send else { return nil }
      let done = await send(OtherWays.command(from: doorway), Date())
      WidgetCenter.shared.reloadAllTimelines()
      let now = Date()
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = .autoupdatingCurrent
      let files = WidgetFiles.read()
      let zoned = calendar
      let messages = Messenger(
        appName: AppName.current.text, plan: DayPlan(files.day, calendar: zoned),
        history: files.history, calendar: { zoned })
      return OtherWays.reply(
        to: done, at: now, in: calendar, day: files.day, messages,
        WidgetWords(name: .current))
    }

    /// After the app has changed something a widget shows.
    public static func redraw() {
      WidgetCenter.shared.reloadAllTimelines()
    }

    static func goToBed(asked friend: UUID) async {
      guard let send else { return }
      _ = await send(.lock(.lockNow(from: .friend)), Date())
      _ = await send(.friends(.doneWithGoToBed(friend)), Date())
      WidgetCenter.shared.reloadAllTimelines()
    }

    static func perform(_ text: String) async {
      guard let tap = WidgetTap(text: text), let send else { return }
      let counted = await tapper.tap(
        tap, closed: !hasBeenInFront, uptime: ProcessInfo.processInfo.systemUptime,
        clock: { Date() }, send: { await send($0, Date()) })
      if let counted {
        NotificationCenter.default.post(
          name: Notification.Name("widget.tapped"), object: nil, userInfo: counted)
      }
      WidgetCenter.shared.reloadAllTimelines()
    }
  }
#endif
