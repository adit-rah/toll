#if os(iOS)
  @preconcurrency import ActivityKit
  import Foundation
  import TollCore
  import TollLockScreen
  import UIKit
  import WidgetKit

  /// The Lock Screen (D159): hands iOS the pause's Live Activity and the widget's new timeline. The
  /// rules are TollCore's `PauseActivity` and `LockScreenTimeline`; this only asks iOS. Nothing is
  /// pushed: no push token is asked for, and the countdown runs on the phone from the times given.
  @MainActor
  public enum LockScreenAdapter {
    /// The pauses given an activity while the app ran, so one swiped away isn't started again.
    private static var shown: Set<String> = []
    /// The widget's timeline as last handed to iOS (`LockScreenTimeline.signature`), kept across
    /// launches so a launch in the background by a region event spends no reload on the same lines.
    private static let handedKey = "lockScreen.widgetSignature"
    /// Each timeline worked out gets the next number; only the latest may be handed to iOS, since
    /// the ones worked out off the main thread can finish in any order.
    private static var generation = 0

    /// Starts, updates or ends the pause's Live Activity. iOS starts one only while Dusk is in
    /// front; refused, the next change tries again. Live Activities turned off for Dusk in iOS
    /// Settings start nothing.
    public static func sync(_ wanted: PauseActivity?) {
      let running = Activity<PauseActivityAttributes>.activities.filter {
        $0.activityState == .active || $0.activityState == .stale
      }
      let plan = PauseActivity.sync(
        wanted: wanted, running: running.map(\.content.state.pause), shown: shown)
      for index in plan.end {
        let activity = running[index]
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
      }
      if let index = plan.update, let wanted {
        let activity = running[index]
        Task { await activity.update(content(wanted)) }
      }
      guard let start = plan.start, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
      // Refused in the background (a region event's launch): the next change in front tries again.
      let started = try? Activity.request(
        attributes: PauseActivityAttributes(pause: start.id), content: content(start),
        pushType: nil)
      if started != nil { shown.insert(start.id) }
    }

    /// Stale at its end: if Dusk doesn't run to end it, the Lock Screen says it locked again.
    private static func content(_ pause: PauseActivity)
      -> ActivityContent<PauseActivityAttributes.ContentState>
    {
      ActivityContent(state: .init(pause: pause), staleDate: pause.staleAt)
    }

    /// Whether a Dusk widget is on the Lock Screen: with none, no timeline is worked out. When iOS
    /// can't say, it's taken as placed.
    public nonisolated static func widgetPlaced() async -> Bool {
      guard let placed = try? await WidgetCenter.shared.currentConfigurations() else { return true }
      return placed.contains { $0.kind == LockScreenTimeline.widgetKind }
    }

    /// The number for a timeline about to be worked out.
    public static func nextGeneration() -> Int {
      generation += 1
      return generation
    }

    /// Asks iOS to read the widget's timeline again, only when it would show something new, and
    /// only for the latest timeline worked out: an older one finishing late is dropped.
    public static func handWidget(_ signature: String, generation worked: Int) {
      guard worked == generation else { return }
      let defaults = UserDefaults.standard
      guard defaults.string(forKey: handedKey) != signature else { return }
      defaults.set(signature, forKey: handedKey)
      WidgetCenter.shared.reloadTimelines(ofKind: LockScreenTimeline.widgetKind)
    }

    /// A new time zone, or the clock changed (a daylight-saving night, a time set by hand): the
    /// widget's timeline was worked out by the old calendar. Only the app watches for it: the
    /// monitor runs under a few megabytes and never loads WidgetKit (D159).
    public static func watchClock(_ changed: @escaping @MainActor @Sendable () -> Void) {
      let names = [
        Notification.Name.NSSystemTimeZoneDidChange,
        UIApplication.significantTimeChangeNotification,
      ]
      for name in names {
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
          MainActor.assumeIsolated { changed() }
        }
      }
    }

    /// Every launch into the foreground and every foreground hands iOS the timeline again, and so
    /// does a change of time zone or clock: from the app in front a reload costs the widget none of
    /// its daily ones, and after a restart the widget may have read nothing before the first
    /// unlock and still be showing "Dusk".
    public static func forgetWidget() {
      UserDefaults.standard.removeObject(forKey: handedKey)
    }
  }
#endif
