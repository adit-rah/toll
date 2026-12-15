import Foundation

extension Copy {
  /// Turning Dusk off from Settings, and back on from Tonight or Settings (D141). Plain facts: what
  /// stops, what stays, and when it's back.
  public enum TurnOff {
    public static let row = "Turn \(name) off"
    public static let rowDetail = "For tonight, a week, or until you turn it on"
    /// While something is locked, a pause included: it isn't a way out of the lock.
    public static func after(_ time: String) -> String { "You can turn \(name) off after \(time)" }
    public static let isOff = Home.isOff
    public static let turnOn = Home.turnOn
    /// "Turn on" alone has no object for VoiceOver.
    public static let turnOnSpoken = "Turn \(name) on"
    public static let turnOnHint = "Blocks lock on their hours again, from now."

    public static let title = "Turn \(name) off"
    public static let body =
      "Nothing locks while it's off, and there's no heads-up or Dawn. Your blocks, pauses and settings stay as they are."
    /// Only during the free nights: up to this many more nights off are skipped (D141, D146).
    public static func freeNights(_ skips: Int) -> String {
      skips == 1
        ? "Up to 1 night while it's off doesn't count toward your free nights."
        : "Up to \(skips) nights while it's off don't count toward your free nights."
    }
    /// The sheet, when the length chosen goes past the skips left (D146).
    public static func skipsLeft(_ left: Int) -> String {
      switch left {
      case 0: "Nights off now use your free nights."
      case 1: "1 more night off doesn't count. After that, nights off use your free nights."
      default:
        "\(left) more nights off don't count. After that, nights off use your free nights."
      }
    }
    /// Tonight while off, once the skips are used up (D146): one sentence under "Back on …" (#284).
    /// The number keeps its word on its line at the largest sizes.
    public static func skipsUsed(_ free: Int) -> String {
      "Nights off now use your free nights: \(free)\u{00A0}left."
    }
    /// The one notification, on the day the skips run out (D146): plain, not urgent.
    public static let noticeTitle = "\(name) is still off"
    public static func noticeBody(_ free: Int) -> String {
      "From tonight, nights off use your free nights. \(free)\u{00A0}left."
    }
    public static let tonight = "Tonight"
    public static let week = "A week"
    public static let untilOn = "Until I turn it on"
    public static let untilOnDetail = "Turn it on from Tonight or Settings."
    public static let turnOff = "Turn off"
    public static let cancel = Door.cancel
    /// Refused: something locked since the sheet opened.
    public static let cannot = "You can turn \(name) off once nothing is locked."

    /// Under "Dusk is off" on Tonight and in Settings: when it's back, or that it waits for the
    /// person.
    public static func until(_ date: Date?, now: Date, calendar: Calendar = .current) -> String {
      guard let date else { return untilTurnedOn }
      return backOn(date, now: now, calendar: calendar)
    }
    public static let untilTurnedOn = "Until you turn it on"

    /// "Back on at 7:15 am" today, "tomorrow", within the week by its day, and further on with its
    /// date, so a week from today's weekday doesn't read as today.
    public static func backOn(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
      let at = time(date, in: calendar)
      if calendar.isDate(date, inSameDayAs: now) { return "Back on at \(at)" }
      let days =
        calendar.dateComponents(
          [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)
        ).day ?? 0
      if days == 1 { return "Back on tomorrow at \(at)" }
      if days < 7 { return "Back on \(weekday(date, in: calendar)) at \(at)" }
      let locale = calendar.locale.flatMap { $0.identifier.isEmpty ? nil : $0 } ?? .current
      let formatter = DateFormatter()
      formatter.locale = locale
      formatter.calendar = calendar
      formatter.timeZone = calendar.timeZone
      formatter.setLocalizedDateFormatFromTemplate("EEEEMMMd")
      return "Back on \(formatter.string(from: date)) at \(at)"
    }
  }
}
