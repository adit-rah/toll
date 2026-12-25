import Foundation
import LockRules

/// Apple's calls, one for one and with nothing decided, so a test can be an iPhone that refuses,
/// forgets, is late or restarts.
public protocol ScreenTime {
  func access() -> Access
  func timers() -> [String]
  /// False when iPhone refused it. One that's running under this name is replaced.
  func start(_ name: String, _ hours: TimerHours) -> Bool
  func stop(_ names: [String])
  func shut(_ shield: String, _ apps: AppChoice)
  func open(_ shield: String)
  func isShut(_ shield: String) -> Bool
  /// Whether these still stand for something iPhone can lock.
  func canRead(_ apps: AppChoice) -> Bool
}

/// A timer as iPhone takes it: by the clock on the wall, wherever the phone is.
public struct TimerHours: Equatable, Sendable {
  public var start: DateComponents
  public var end: DateComponents
  public var repeats: Bool
  /// Minutes before the end, for one more wake.
  public var warning: Int?

  init(_ timer: LockTimer, in calendar: Calendar) {
    switch timer.hours {
    case .daily(let from, let to):
      start = DateComponents(hour: from.hour, minute: from.minute)
      end = DateComponents(hour: to.hour, minute: to.minute)
      repeats = true
      warning = timer.secondLook.map { (to.minutes - from.minutes + 1440) % 1440 - $0 }
    case .once(let span):
      var gregorian = Calendar(identifier: .gregorian)
      gregorian.timeZone = calendar.timeZone
      let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
      start = gregorian.dateComponents(parts, from: span.lock)
      end = gregorian.dateComponents(parts, from: span.unlock)
      repeats = false
      warning = timer.secondLook.map { Int(span.unlock.timeIntervalSince(span.lock) / 60) - $0 }
    }
    if let minutes = warning, minutes <= 0 { warning = nil }
  }
}
