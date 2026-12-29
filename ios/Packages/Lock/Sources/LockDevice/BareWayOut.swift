import Foundation
import LockRules

/// The way out for an app that can't open. It asks only iPhone, and waits for none of our files: one of
/// them may be what the app is stuck on. Make it where it's used, off the main thread.
public struct BareWayOut {
  public struct Opened: Equatable, Sendable {
    /// When apps lock again. Nil when iPhone refused the timer: they're open all the same, until the
    /// lock is next woken. Then nothing is left that says so, and the night's record misses this one.
    public var locksAgain: Date?
    public init(locksAgain: Date?) { self.locksAgain = locksAgain }
  }

  let screenTime: any ScreenTime
  let wait: (TimeInterval) -> Void
  /// Removes what the widget reads and what a page goes by, which say apps are locked. It mustn't take
  /// any time here.
  let forget: () -> Void
  init(
    _ screenTime: any ScreenTime,
    wait: @escaping (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) },
    forget: @escaping () -> Void = {}
  ) {
    self.screenTime = screenTime
    self.wait = wait
    self.forget = forget
  }
  #if os(iOS)
    public init() {
      self.init(
        AppleScreenTime(),
        forget: {
          WayOutUsed.here.again()
          Self.files.async { SharedFolder()?.remove(LockFiles.answer) }
        })
    }
    private static let files = DispatchQueue(label: "way-out", qos: .userInitiated)
  #endif

  private var shields: [String] {
    OldNames.shields + (0..<LockNumbers.shields).map(PhoneLock.shield)
  }

  /// Opens every app, and then asks for the timer that locks them again. When nothing is locked too: the
  /// lock's own "It's urgent" may have got only halfway. It answers at once, or after 3 seconds when
  /// iPhone refuses the timer. Apps are open from the start. `now` is when they tapped, the same as the lock
  /// was given: it goes by that to know this use from another.
  public func open(at now: Date, in calendar: Calendar) -> Opened {
    openEveryApp()
    // A look at the lock that was going on may shut them once more. It asks for this timer after that,
    // so whichever comes last opens them.
    defer { openEveryApp() }
    let end = LockBook.endOfWayOut(tappedAt: now)
    let timers = LockBook.wayOutTimers(until: end, in: calendar)
    func isTaken(_ timer: LockTimer) -> Bool {
      screenTime.start(timer.name, TimerHours(timer, in: calendar))
    }
    if timers.contains(where: isTaken) { return Opened(locksAgain: end) }
    // iPhone takes 20 at most. No lock depends on this one, and the lock's next look sets it again.
    let hadMidday = screenTime.timers().contains(LockBook.middayName)
    screenTime.stop([LockBook.middayName])
    if timers.contains(where: isTaken) { return Opened(locksAgain: end) }
    if hadMidday { _ = isTaken(LockBook.midday) }
    stayOpen()
    return Opened(locksAgain: nil)
  }

  /// Without the timer, a look that was going on can't tell that anyone was here. So it's given time to
  /// end, and whatever it shuts is opened again.
  private func stayOpen() {
    for _ in 0..<LockNumbers.looksAfterRefusal {
      wait(LockNumbers.betweenThose)
      openEveryApp()
    }
  }

  /// It's counted first: the app's own look shuts nothing after that. A look that was going on may have
  /// written the widget's answer again too.
  private func openEveryApp() {
    forget()
    for shield in shields { screenTime.open(shield) }
  }

  /// What iPhone holds right now, not what a file says.
  public func areAppsLocked() -> Bool { shields.contains { screenTime.isShut($0) } }

  /// The names of the timers iPhone holds.
  public func timers() -> [String] { screenTime.timers() }
}
