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
  /// What the clock says by now.
  let clock: () -> Date
  let wait: (TimeInterval) -> Void
  /// Removes what the widget reads and what a page goes by, which say apps are locked. It mustn't take
  /// any time here.
  let forget: () -> Void
  /// Says on the disk that they're let out, for the looks of every program.
  let mark: OutOnDisk
  /// Has the lock looked at, for when this one may no longer open anything. Nobody waits for it.
  let look: () -> Void
  init(
    _ screenTime: any ScreenTime, clock: @escaping () -> Date,
    disk: @escaping @Sendable () -> (any LockDisk)?,
    alone: @escaping @Sendable (() -> Void) -> Void = { $0() }, look: @escaping () -> Void,
    wait: @escaping (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) },
    forget: @escaping () -> Void = {}
  ) {
    self.screenTime = screenTime
    self.clock = clock
    mark = OutOnDisk(disk, alone: alone)
    self.look = look
    self.wait = wait
    self.forget = forget
  }
  #if os(iOS)
    public init() {
      self.init(
        AppleScreenTime(), clock: { Date() }, disk: { SharedFolder() },
        alone: LockHere.aloneInTheFolder, look: LockHere.lookAside,
        forget: {
          WayOutUsed.here.again()
          Self.files.async { SharedFolder()?.remove(LockFiles.answer) }
        })
    }
    private static let files = DispatchQueue(label: "way-out", qos: .userInitiated)
  #endif

  /// This lock's first: they hold the apps shut, and each one before them is a call someone waits for.
  private var shields: [String] {
    (0..<LockNumbers.shields).map(PhoneLock.shield) + OldNames.shields
  }

  /// What someone asked for, and for how long they're let out by it.
  private struct Wish {
    let tap: Date
    let end: Date
    let name: String
    /// When apps were first opened for it.
    var opened: Date?
  }

  /// Asks for a look a minute later, then for the timer that locks them again, and opens every app: at once when
  /// iPhone has answered, and without its answer after half a second. When nothing is locked too: the lock's own "It's urgent" may
  /// have got only halfway. It comes back when iPhone has answered, or 3 seconds after iPhone refuses the timer.
  /// `now` is when they tapped, the same as the lock was given: it goes by that to know this use from
  /// another.
  public func open(
    at now: Date, in calendar: Calendar, _ way: LockCommand = .unlock(.urgent)
  ) -> Opened {
    let done = Awake.hold()
    defer { done() }
    let began = ContinuousClock.now
    func patience() -> TimeInterval {
      max(0, LockNumbers.timerLasts - began.duration(to: .now) / .seconds(1))
    }
    let (end, timers) = LockBook.timers(after: way, tappedAt: now, in: calendar)
    var wish = Wish(
      tap: now, end: end, name: "\(timers.first?.name ?? "").\(Int.random(in: 0..<1_000_000))")
    // iPhone takes these calls from any thread.
    nonisolated(unsafe) let screenTime = screenTime
    let soon = LockBook.lookSoon(after: now, in: calendar)
    // The first of all. Wherever the app ends after the mark, that look finds it, opens apps if they aren't yet,
    // and has timers of its own to try.
    let looksSoon = Aside { screenTime.start(soon.name, TimerHours(soon, in: calendar)) }
    _ = looksSoon.value(within: patience())
    mark.leave(wish.name)
    defer { mark.isOver(wish.name) }
    let asked = Aside { Self.ask(timers, soon, in: calendar, of: screenTime) }
    let inTime = asked.value(within: patience())
    openEveryApp(wish)
    wish.opened = clock()
    let isTaken = inTime ?? asked.value()
    // A look at the lock may have been in the middle of shutting them, with nothing to tell it that someone
    // was let out.
    if inTime == nil { openEveryApp(wish) }
    if !isTaken { stayOpen(wish) }
    return Opened(locksAgain: isTaken ? end : nil)
  }

  private static func ask(
    _ timers: [LockTimer], _ soon: LockTimer, in calendar: Calendar, of screenTime: any ScreenTime
  ) -> Bool {
    func isTaken(_ timer: LockTimer) -> Bool {
      screenTime.start(timer.name, TimerHours(timer, in: calendar))
    }
    if timers.contains(where: isTaken) { return true }
    // iPhone takes 20 at most. No lock depends on these two, and the lock's next look sets the first again.
    let hadMidday = screenTime.timers().contains(LockBook.middayName)
    screenTime.stop([LockBook.middayName, soon.name])
    let isIt = timers.contains(where: isTaken)
    _ = isTaken(soon)
    if !isIt, hadMidday { _ = isTaken(LockBook.midday) }
    return isIt
  }

  /// Without the timer and with a disk that's stuck, a look that was going on can't tell that anyone was here. So it's given time to
  /// end, and whatever it shuts is opened again.
  private func stayOpen(_ wish: Wish) {
    for _ in 0..<LockNumbers.looksAfterRefusal {
      wait(LockNumbers.betweenThose)
      guard openEveryApp(wish) else { return }
    }
  }

  /// iPhone can put the app to sleep between any two of these calls, for hours. What was asked for may be over
  /// then, or they've locked their apps again. So it's asked right before each call and after the last, and when
  /// it's over the lock is looked at instead. The widget and the pages are told first: the app's own look shuts
  /// nothing after that.
  @discardableResult
  private func openEveryApp(_ wish: Wish) -> Bool {
    guard isStill(wish) else { return isOver() }
    forget()
    for shield in shields {
      guard isStill(wish) else { return isOver() }
      screenTime.open(shield)
    }
    return isStill(wish) || isOver()
  }
  private func isOver() -> Bool {
    look()
    return false
  }

  /// Where nobody can say whether the mark is still there, it opens apps the first time, and again only right
  /// after that. Nor does it when the clock was set back since: then nothing says how long ago that was.
  private func isStill(_ wish: Wish) -> Bool {
    let time = clock()
    guard time < wish.end else { return false }
    let isThere = mark.isThere(wish.name)
    guard let opened = wish.opened else { return isThere ?? true }
    guard time >= opened - LockNumbers.putRight else { return false }
    return isThere ?? (time < opened + LockNumbers.wishLasts)
  }

  /// What iPhone holds right now, not what a file says.
  public func areAppsLocked() -> Bool { shields.contains { screenTime.isShut($0) } }

  /// The names of the timers iPhone holds.
  public func timers() -> [String] { screenTime.timers() }
}
