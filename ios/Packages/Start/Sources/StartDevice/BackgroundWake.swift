#if os(iOS)
  import BackgroundTasks
  import Foundation
  import SavedFiles

  /// Being woken now and then with no page, to plan messages again, finish saves and draw the widget.
  /// iPhone decides when, and may not.
  public enum BackgroundWake {
    public static let name = Saved.wake.file.id
    static let hours = 4.0

    public static func ask(at now: Date) {
      let request = BGAppRefreshTaskRequest(identifier: name)
      request.earliestBeginDate = now.addingTimeInterval(hours * 3600)
      // Refused in the Simulator and when they've turned it off: the app plans as it's used.
      try? BGTaskScheduler.shared.submit(request)
    }
  }
#endif
