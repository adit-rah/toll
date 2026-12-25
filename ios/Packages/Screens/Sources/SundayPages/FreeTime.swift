import Foundation
import Promises
import Words

/// How much free time the week had, the first thing Sunday says when it's known.
struct FreeWeek {
  /// The week's seven nights, oldest first. Nil is a night nothing is known about.
  let nights: [Night]
  let minutes: [Int?]
  /// The week before, only when as many of its nights are known, so the two can be compared.
  let before: [Int?]?

  var total: Int { minutes.compactMap { $0 }.reduce(0, +) }
  var difference: Int? { before.map { total - $0.compactMap { $0 }.reduce(0, +) } }

  /// The one or two nights that make up most of the difference, in the week's order. Empty when it's
  /// spread over more than that.
  var mostly: [Night] {
    guard let before, let difference, difference != 0 else { return [] }
    let sign = difference > 0 ? 1 : -1
    let changes = zip(minutes, before).enumerated().compactMap { index, pair in
      pair.0.flatMap { now in pair.1.map { (index: index, by: (now - $0) * sign) } }
    }.filter { $0.by > 0 }.sorted { ($0.by, $1.index) > ($1.by, $0.index) }
    let half = abs(difference) / 2
    for count in 1...2 where changes.prefix(count).reduce(0, { $0 + $1.by }) > half {
      return changes.prefix(count).map(\.index).sorted().map { nights[$0] }
    }
    return []
  }
}

extension Looking {
  /// Fewer known nights than this say nothing about a week.
  private static let enough = 5
  /// Weeks this close are about the same.
  static let aboutTheSame = 30

  var freeWeek: FreeWeek? {
    guard ready, !first, let night else { return nil }
    let held = Dictionary(now.freeNights.map { ($0.night, $0.minutes) }) { _, new in new }
    func week(back: Int) -> [Night] {
      (-7..<0).map { night.adding($0 - back, in: now.calendar) }
    }
    let nights = week(back: 0)
    let minutes = nights.map { held[$0] }
    let before = week(back: 7).map { held[$0] }
    let known = minutes.compactMap { $0 }.count
    guard known >= Self.enough, minutes.compactMap({ $0 }).contains(where: { $0 > 0 }) else {
      return nil
    }
    return FreeWeek(
      nights: nights, minutes: minutes,
      before: before.compactMap { $0 }.count == known ? before : nil)
  }

  /// One bar a night, with the two longest said above theirs.
  func freeChart(_ week: FreeWeek, _ words: SundayWords) -> Chart {
    let longest = Set(
      week.minutes.enumerated().compactMap { index, minutes in
        minutes.flatMap { $0 > 0 ? (index, $0) : nil }
      }.sorted { ($0.1, $1.0) > ($1.1, $0.0) }.prefix(2).map(\.0))
    let marks = week.nights.indices.map { index in
      let minutes = week.minutes[index]
      return Chart.Mark(
        day(week.nights[index]), from: minutes,
        value: longest.contains(index) ? minutes.map(barLength) : nil)
    }
    return Chart(.bars, marks: marks, lines: [], spoken: words.freeChart)
  }

  /// A bar is narrow, so under an hour or on the hour is said short, as both together are.
  private func barLength(_ minutes: Int) -> Phrase {
    let full = Format.length(minutes: minutes)
    let (hours, rest) = (minutes / 60, minutes % 60)
    guard hours == 0 || rest == 0 else { return full }
    return Phrase(hours == 0 ? "\(rest)\u{a0}min" : "\(hours)\u{a0}h", spoken: full.voice)
  }

  func weekdayName(_ night: Night) -> String {
    Format.weekday(now.date(of: night), in: now.calendar)
  }
}

extension ReviewPages {
  static func freeTime(_ week: FreeWeek, _ looking: Looking, _ words: SundayWords) -> Page {
    var parts: [Part] = [.chart(looking.freeChart(week, words))]
    if let difference = week.difference {
      let days = week.mostly.map(looking.weekdayName)
      parts.append(
        .words(
          abs(difference) < Looking.aboutTheSame
            ? words.sameFreeTime
            : words.freeTimeChanged(
              by: Format.length(minutes: abs(difference)), more: difference > 0, mostly: days)))
    }
    return Page(
      .sunday, .list, wayOut: .close, step: step(.sunday, looking),
      title: words.hadFreeTime(Format.length(minutes: week.total)), parts: parts,
      main: PageButton("next", words.shared.next, .main))
  }
}
