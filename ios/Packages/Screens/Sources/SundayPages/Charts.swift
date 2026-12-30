import Foundation
import Pages
import PlanEngine
import Promises
import Words

/// Marks down the side are minutes after noon, so later is lower.
private func afterNoon(_ time: TimeOfDay) -> Int { (time.minutes + 720) % 1440 }

extension Looking {
  /// When they got up, one mark a day. Weekends are squares. No day is marked as late.
  func wakeChart(_ week: Week, _ words: SundayWords) -> Chart? {
    guard !week.wakes.isEmpty else { return nil }
    let marks = (-7..<0).map { back -> Chart.Mark in
      let night = week.review.adding(back, in: now.calendar)
      let time = week.wakes.first { $0.night == night }?.time
      // A night's wake-up is the next morning.
      return Chart.Mark(
        day(night.adding(1, in: now.calendar)), from: time.map(afterNoon),
        second: night.isWeekend(in: now.calendar))
    }
    let times =
      week.wakes.map { afterNoon($0.time) } + (week.usualWake.map { [afterNoon($0)] } ?? [])
    let band = week.usualWake.map {
      (afterNoon($0) - 30)...(afterNoon($0) + 30)
    }
    return Chart(
      .dots, marks: marks, lines: lines(covering: times), band: band, spoken: words.gotUpChart)
  }

  /// How long each evening's free time was.
  func freeChart(_ week: FreeWeek, _ words: SundayWords) -> Chart {
    let marks = week.evenings.enumerated().map { index, evening in
      Chart.Mark(
        day(evening.night), from: evening.minutes,
        value: week.standOut.contains(index)
          ? evening.minutes.map(Format.length(minutes:)) : nil)
    }
    return Chart(.bars, marks: marks, lines: [], spoken: words.freeChart)
  }

  /// When they fell asleep, the last 7 nights.
  func sleepChart(_ starts: [SleepStart], _ words: SundayWords) -> Chart {
    let marks = (-7..<0).map { back -> Chart.Mark in
      let night = now.night.adding(back, in: now.calendar)
      let time = starts.first { $0.night == night }?.time
      return Chart.Mark(day(night), from: time.map(afterNoon))
    }
    return Chart(
      .dots, marks: marks, lines: lines(covering: starts.map { afterNoon($0.time) }),
      spoken: words.asleepChart)
  }

  private func day(_ night: Night) -> Phrase {
    let name = Format.weekday(now.date(of: night), in: now.calendar)
    return Phrase(String(name.prefix(1)), spoken: name)
  }

  /// An hour apart, at least three, around everything marked.
  private func lines(covering values: [Int]) -> [Chart.Line] {
    guard let low = values.min(), let high = values.max() else { return [] }
    var from = low / 60
    var to = (high + 59) / 60
    while to - from < 2 {
      to += 1
      if to - from < 2 { from -= 1 }
    }
    let step = max(1, (to - from + 2) / 4)
    return stride(from: from, through: to, by: step).map { hour in
      let time = TimeOfDay(minutes: (hour * 60 + 720) % 1440)
      return Chart.Line(at: hour * 60, Phrase(Format.time(time, .short)))
    }
  }
}
