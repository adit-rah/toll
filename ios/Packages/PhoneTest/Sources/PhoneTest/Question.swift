/// What a phone is asked, one page each. The raw value starts every entry's kind.
public enum Question: String, CaseIterable, Sendable, Identifiable {
  case setup
  case alarms, note, link, health, daylight, place
  case widget, refresh
  case five, update, app, delete, calls, memory

  public var id: String { rawValue }

  public var title: String {
    switch self {
    case .setup: "Is my iPhone set up right?"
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
      "Add the widget, swipe this app away and tap its button, 50 times. Restart the phone now and then."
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

  /// Whether the page locks apps. Every such lock ends by itself within 15 minutes, which takes
  /// Screen Time access and the lock timer.
  public var locks: Bool {
    switch self {
    case .five, .update, .app, .delete, .calls, .memory, .widget, .refresh: true
    case .setup, .alarms, .note, .link, .health, .daylight, .place: false
    }
  }

  /// The extensions the app must be built with, by their extension point.
  public var needsExtensions: [ExtensionKind] {
    switch self {
    case .five, .update, .memory, .delete, .calls: [.monitor]
    case .app: [.monitor, .shieldAction]
    case .widget: [.monitor, .widget]
    case .refresh: [.monitor, .widget, .shieldAction]
    case .setup, .alarms, .note, .link, .health, .daylight, .place: []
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
