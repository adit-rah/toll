/// What a phone is asked, one page each. The raw value starts every entry's kind.
public enum Question: String, CaseIterable, Sendable, Identifiable {
  case setup
  /// Tried on the lock the app ships.
  case clocksBack, reinstall, clockMoves, timerList, wakesAfter, accessOff
  case carried, reach, urgent, ontime, erase
  case alarms, note, link, health, daylight, place
  case widget, refresh
  case five, update, app, delete, calls, memory

  public var id: String { rawValue }

  public var title: String {
    switch self {
    case .setup: "Is my iPhone set up right?"
    case .carried: "Your old lock came over"
    case .reach: "Can you still call and text?"
    case .clocksBack: "The night the clocks go back"
    case .reinstall: "Timers after deleting the app"
    case .clockMoves: "How often iPhone moves its clock (read by itself)"
    case .timerList: "The list of timers when one wakes (read by itself)"
    case .wakesAfter: "Wakes after an update or a new time zone (read by itself)"
    case .accessOff: "What can be read with access off (read by itself)"
    case .urgent: "“It’s urgent” always opens your apps"
    case .ontime: "Locks and unlocks on time, app closed"
    case .erase: "Delete everything"
    case .alarms: "20 alarms on a locked phone"
    case .note: "A quiet notification"
    case .link: "A link that opens the app"
    case .health: "Health on a locked phone"
    case .daylight: "Daylight"
    case .place: "A place, with the app closed"
    case .widget: "A widget button, with the app closed"
    case .refresh: "The widget after a tap on a locked app"
    case .five: "Unlock for 5 minutes"
    case .update: "Install an update during a lock"
    case .app: "Which app was tapped"
    case .delete: "Delete the app during a lock"
    case .calls: "Calls in a locked chat app"
    case .memory: "The lock timer's memory"
    }
  }

  public var whatToDo: String {
    switch self {
    case .setup:
      "Tap Ask and check, allow what iPhone asks, then share the results."
    case .carried:
      "Before you update from v0.3.11, screenshot its lock and unlock times, how many apps are "
        + "chosen and any daytime lock. Update without deleting it. Then tap Show what came over."
    case .reach:
      "“It’s urgent” below opens everything, so tap it if you're stuck. Choose apps while nothing "
        + "is locked, lock, look, then answer. Try the links only with your own number or a "
        + "friend who knows: never an emergency or crisis number."
    case .clocksBack:
      "5 minutes. Set your lock to 12:50 am – 1:05 am. In Settings → General → Date & Time, turn "
        + "off Set Automatically and set 12:48 am on the date below. Tap Start watching and lock "
        + "the phone. Come back 2 hours later, read the result and turn Set Automatically on."
    case .reinstall:
      "5 minutes. Tap Lock now, delete the app, install it again from TestFlight, and before "
        + "setting anything up come here and tap Look."
    case .clockMoves, .timerList, .wakesAfter, .accessOff:
      "Nothing to do: the app reads this by itself."
    case .urgent:
      "In the 6 hours before your lock time: tap Lock now, then It’s urgent, then Lock again. "
        + "10 times, once during the wait for 5 minutes. A chosen app should open every time."
    case .ontime:
      "Tap Start counting once. Then leave this app closed from 10 minutes before your lock time "
        + "until 10 minutes after, and the same at your unlock time. 3 nights. Say what you saw."
    case .erase:
      "Share your results first. Tap Lock now, then Delete everything. Say whether a chosen app "
        + "opened, and after your next lock time whether anything locked."
    case .alarms:
      "Set alarms, lock the phone, and press Stop on each as soon as it rings. Say so here if one rang late or not at all."
    case .note:
      "Tap, lock the phone and watch it for one minute. Then say whether the screen lit up."
    case .link:
      "Tap Copy, paste the link into Notes, swipe this app away and tap the link."
    case .health:
      "Tap, lock the phone at once and leave it for a minute. Then unlock and come back."
    case .daylight:
      "Walk outside with your watch for 5 minutes, tap when you're back in, and open this page now and then."
    case .place:
      "Tap where you are, swipe this app away, then walk 300 metres off and back, 10 times in all."
    case .widget:
      "Add the widget, swipe this app away and tap Lock now on it, then Undo. 150 times. Restart "
        + "the phone now and then."
    case .refresh:
      "Lock, open a locked app and tap its button, then look at the widget. 20 times."
    case .five:
      "Tap Unlock for 5 minutes, swipe this app away and keep using a chosen app until it locks."
    case .update:
      "Start a lock, install a new build from TestFlight, and open this app before and after it ends."
    case .app:
      "Choose a whole group, lock it, open 3 of its apps and tap the button on each. Again after a restart."
    case .delete:
      "Share your results, lock, delete this app, install it again and say if your apps opened. Then offload."
    case .calls:
      "Lock a chat app, have someone call you in it and by phone, and say what happened."
    case .memory:
      "Nothing to do. Every lock timer that wakes writes down how much memory it had left."
    }
  }

  /// Asked through the commands the app's own screens send, to the lock it ships.
  public var usesRealLock: Bool {
    switch self {
    case .carried, .reach, .urgent, .ontime, .erase, .widget, .clocksBack, .reinstall: true
    default: false
    }
  }

  /// Whether it needs a lock of its own, which this build doesn't have: no page and no button.
  /// Read by the way: a row in the results and no page.
  public var isQuiet: Bool {
    [.clockMoves, .timerList, .wakesAfter, .accessOff].contains(self)
  }

  public var locks: Bool {
    switch self {
    case .five, .update, .app, .delete, .calls, .memory, .refresh: true
    case .setup, .clocksBack, .reinstall, .clockMoves, .timerList, .wakesAfter, .accessOff,
      .carried, .reach, .urgent, .ontime, .erase, .widget, .alarms, .note, .link,
      .health,
      .daylight,
      .place:
      false
    }
  }

  /// The extensions the app must be built with, by their extension point.
  public var needsExtensions: [ExtensionKind] {
    switch self {
    case .five, .update, .memory, .delete, .calls: [.monitor]
    case .app: [.monitor, .shieldAction]
    case .widget: [.widget]
    case .refresh: [.monitor, .widget, .shieldAction]
    case .setup, .clocksBack, .reinstall, .clockMoves, .timerList, .wakesAfter, .accessOff,
      .carried, .reach, .urgent, .ontime, .erase, .alarms, .note, .link, .health,
      .daylight,
      .place:
      []
    }
  }
}

public enum ExtensionKind: String, Sendable, CaseIterable {
  case monitor = "com.apple.deviceactivity.monitor-extension"
  case shieldAction = "com.apple.ManagedSettings.shield-action-service"
  case widget = "com.apple.widgetkit-extension"

  public var name: String {
    switch self {
    case .monitor: "lock timer"
    case .shieldAction: "locked screen button"
    case .widget: "widget"
    }
  }
}
