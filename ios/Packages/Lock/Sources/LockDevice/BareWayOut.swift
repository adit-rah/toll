import Foundation
import LockRules
import Promises

/// The way out for an app that can't open. It asks only iPhone, and waits for none of our files: one of
/// them may be what the app is stuck on. Make it where it's used, off the main thread.
public struct BareWayOut {
  public struct Opened: Equatable, Sendable {
    /// When apps lock again, or after "I'm up" when the lock is looked at next. Nil when iPhone refused the timer: they're open all the same, until the
    /// lock is next woken.
    public var locksAgain: Date?
    public init(locksAgain: Date?) { self.locksAgain = locksAgain }
  }

  let screenTime: any ScreenTime
  let wait: (TimeInterval) -> Void
  /// Removes what the widget reads and what a page goes by, which say apps are locked. It mustn't take
  /// any time here.
  let forget: () -> Void
  /// Says on the disk that they're let out, for the looks of every program.
  let mark: (String) -> Void
  init(
    _ screenTime: any ScreenTime,
    wait: @escaping (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) },
    forget: @escaping () -> Void = {},
    mark: @escaping (String) -> Void = { _ in }
  ) {
    self.screenTime = screenTime
    self.mark = mark
    self.wait = wait
    self.forget = forget
  }
  /// It's there within a few thousandths of a second. A disk that's stuck holds nobody up.
  static func mark(_ name: String, on disk: @escaping @Sendable () -> (any LockDisk)?) {
    let isDone = DispatchSemaphore(value: 0)
    let thread = Thread {
      _ = disk()?.put(Data(name.utf8), at: LockFiles.out)
      isDone.signal()
    }
    thread.qualityOfService = .userInitiated
    thread.start()
    _ = isDone.wait(timeout: .now() + LockNumbers.markLasts)
  }
  #if os(iOS)
    public init() {
      self.init(
        AppleScreenTime(),
        forget: {
          WayOutUsed.here.again()
          Self.files.async { SharedFolder()?.remove(LockFiles.answer) }
        }, mark: { Self.mark($0) { SharedFolder() } })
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
  public func open(
    at now: Date, in calendar: Calendar, _ way: LockCommand = .unlock(.urgent)
  ) -> Opened {
    let (end, timers) = LockBook.timers(after: way, tappedAt: now, in: calendar)
    if let name = timers.first?.name { mark(name) }
    openEveryApp()
    // A look at the lock that was in the middle of shutting them may do so once more. It asks for this mark
    // and this timer after that, so whichever comes last opens them.
    defer { openEveryApp() }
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

  /// Without the timer and with a disk that's stuck, a look that was going on can't tell that anyone was here. So it's given time to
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
