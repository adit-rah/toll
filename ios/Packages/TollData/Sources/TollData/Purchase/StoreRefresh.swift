#if os(iOS)
  import BackgroundTasks
  import Foundation

  /// A background app refresh that reads StoreKit (D163): Monthly renews without Dusk opening,
  /// and the extensions don't ask StoreKit, so iOS is asked to wake the app now and then to
  /// carry the renewal into the state. iOS decides when, or whether; the bounded grace and its
  /// notice don't depend on it. No network but StoreKit's.
  public enum StoreRefresh {
    /// Listed in `BGTaskSchedulerPermittedIdentifiers` (App-Info.plist).
    public static let identifier = "com.advan.toll.store-refresh"
    /// The earliest the next refresh may run after the last.
    static let interval: TimeInterval = 12 * 3600

    /// Registered before launching finishes, as iOS requires; `work` reads StoreKit and applies
    /// what it says.
    @MainActor
    public static func register(_ work: @escaping @MainActor @Sendable () async -> Void) {
      BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: .main) { task in
        // iOS calls this on the main queue, as asked, and hands the task to no one else.
        nonisolated(unsafe) let task = task
        MainActor.assumeIsolated { run(task, work) }
      }
      schedule()
    }

    /// Asks iOS for the next refresh; a pending one with the same identifier is replaced.
    public static func schedule() {
      let request = BGAppRefreshTaskRequest(identifier: identifier)
      request.earliestBeginDate = Date(timeIntervalSinceNow: interval)
      try? BGTaskScheduler.shared.submit(request)
    }

    @MainActor
    private static func run(_ task: BGTask, _ work: @escaping @MainActor @Sendable () async -> Void)
    {
      schedule()
      let job = Task { @MainActor in
        await work()
        task.setTaskCompleted(success: !Task.isCancelled)
      }
      task.expirationHandler = { job.cancel() }
    }
  }
#endif
