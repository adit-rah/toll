import Foundation

extension Copy {
  /// Settings (the design canvas).
  public enum Settings {
    public static let on = "On"
    public static let off = "Off"

    public static func line(_ line: ActivityLine, in calendar: Calendar = .current) -> String {
      switch line {
      case .transition(let transition): self.line(transition, in: calendar)
      case .store(let note): self.line(note, in: calendar)
      }
    }

    /// StoreKit's lookup came back empty, with no error to quote.
    public static let noProduct = "no product returned"

    /// "Dec 2, 2026 9:14 PM · App Store lookup · no product returned": StoreKit's words, for
    /// testers.
    public static func line(_ note: StoreNote, in calendar: Calendar = .current) -> String {
      [
        stamp(note.at, in: calendar), "App Store \(note.problem.stage.rawValue)",
        note.problem.detail ?? noProduct,
      ].joined(separator: middleDot)
    }

    private static func stamp(_ date: Date, in calendar: Calendar) -> String {
      let day = date.formatted(
        Date.FormatStyle(
          date: .abbreviated, time: .omitted, calendar: calendar, timeZone: calendar.timeZone))
      return "\(day) \(time(date, in: calendar))"
    }

    public static func line(_ transition: Transition, in calendar: Calendar = .current) -> String {
      let result = transition.blockOn ? "on" : "off"
      let home = transition.home.map { $0 ? "home" : "away" } ?? "home ?"
      let window = transition.inWindow ? "window" : "no window"
      let change = transition.changed ? "→ \(result)" : "= \(result)"
      let door = transition.door.map { "pause \($0.rawValue)" }
      let blocks = transition.active.map { "blocks \($0.map(\.raw).joined(separator: ","))" }
      let access = transition.screenTime == false ? "Screen Time off" : nil
      return
        ([
          stamp(transition.at, in: calendar), transition.cause.rawValue, change, home,
          window,
        ] + [door, blocks, access].compactMap { $0 }).joined(separator: middleDot)
    }
  }
}
