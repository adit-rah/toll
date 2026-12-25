import Foundation
import Promises

/// The rules for a page between the lock and the unlock that the page itself can break. The stage
/// keeps the others: it fades, dims, holds still and makes buttons bigger. A feature's test asks this
/// about every page it can show at night.
public enum HalfAsleep {
  /// The most choices, and the most outlines, one page may hold.
  public static let mostChoices = 3
  public static let mostOutlines = 4

  public static func faults(_ page: Page, _ now: Snapshot) -> [String] {
    var faults: [String] = []
    var choices = 0
    for part in page.parts {
      switch part {
      case .steppers, .field, .chart, .timeBar, .windows, .segments, .dayBar, .timePicker,
        .dayPicker,
        .listening, .progress, .shapes, .frameColors, .linkPreview:
        faults.append("asks for work or shows something new")
      case .choices(_, let some, _, let many):
        choices += some.count
        if many { faults.append("asks a question with several answers") }
      case .rows(let rows), .group(_, let rows):
        if rows.contains(where: { if case .toggle = $0.end { true } else { false } }) {
          faults.append("has a switch")
        }
      default: break
      }
    }
    if choices > mostChoices { faults.append("more than \(mostChoices) choices") }
    if page.others.count > mostOutlines { faults.append("too many buttons") }
    if page.light == .awakeAtNight {
      if page.main != nil || page.others.contains(where: { $0.kind == .main }) {
        faults.append("a filled button for someone awake at night")
      }
    }
    if page.main == nil, page.wayOut == nil, page.tab == nil {
      faults.append("no way to leave it alone")
    }
    faults += clocks(page, now).map { "a clock time to work out: \($0)" }
    return faults
  }

  /// "For 5 minutes", never "until 1:21 am". The lock's own two times are the only ones allowed.
  static func clocks(_ page: Page, _ now: Snapshot) -> [String] {
    var allowed: Set<String> = []
    if let span = now.lock.span {
      for date in [span.lock, span.unlock] {
        let parts = now.calendar.dateComponents([.hour, .minute], from: date)
        let twelve = ((parts.hour ?? 0) + 11) % 12 + 1
        let minute = parts.minute ?? 0
        allowed.insert("\(twelve):\(minute < 10 ? "0" : "")\(minute)")
      }
    }
    let said = Reading.page(page, .of(page, .locked, .large)).map(\.label).joined(separator: " ")
    return said.matches(of: /\d{1,2}:\d{2}/).map { String($0.output) }
      .filter { !allowed.contains($0) }
  }
}
