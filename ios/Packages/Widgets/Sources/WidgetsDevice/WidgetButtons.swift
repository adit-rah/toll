#if canImport(WidgetKit) && os(iOS)
  import Foundation
  import Promises
  import UIKit
  import WidgetKit
  import WidgetRules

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
