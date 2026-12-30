import Foundation

/// When a held note is given out.
public enum Release {
  /// The next 18:00 UTC: one moment a day for every sender there is, so it says nothing of where
  /// anyone is.
  public static func slot(after now: Date) -> Date {
    let day = ((now.timeIntervalSince1970 - 64800) / 86400).rounded(.down) + 1
    return Date(timeIntervalSince1970: day * 86400 + 64800)
  }

  /// When an answer to a link is given out: every one is held, so that none stands out. By day, a few
  /// minutes on; otherwise a minute between 9 am and 9 pm in the day ahead. `pick` chooses among that
  /// many.
  public static func answer(after now: Date, in calendar: Calendar, pick: (Int) -> Int) -> Date {
    let first = (now.timeIntervalSince1970 / 60).rounded(.up) * 60
    // The hours in which a held answer may be given out.
    func mayGoOut(_ date: Date) -> Bool { (9..<21).contains(calendar.component(.hour, from: date)) }
    if mayGoOut(now) { return Date(timeIntervalSince1970: first + Double(2 + pick(14)) * 60) }
    let minutes = (1..<1440).map { Date(timeIntervalSince1970: first + Double($0 * 60)) }
      .filter(mayGoOut)
    return minutes.isEmpty ? slot(after: now) : minutes[pick(minutes.count)]
  }
}
