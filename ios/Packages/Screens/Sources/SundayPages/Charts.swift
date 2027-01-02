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

  /// When they fell asleep, the last 7 nights, and down to when they woke.
  func sleepChart(_ starts: [SleepStart], wakes: [WakeUp], _ words: SundayWords) -> Chart {
    let marks = (-7..<0).map { back -> Chart.Mark in
      let night = now.night.adding(back, in: now.calendar)
      let time = starts.first { $0.night == night }?.time
      let woke = time == nil ? nil : wakes.first { $0.night == night }?.time
      return Chart.Mark(day(night), from: time.map(afterNoon), to: woke.map(afterNoon))
    }
    let shown = marks.flatMap { [$0.from, $0.to].compactMap(\.self) }
    return Chart(
      .dots, marks: marks, lines: lines(covering: shown, atMost: 4), spoken: words.asleepChart)
  }

  /// The same before there's anything to show: its days and the hours of their own nights, with nothing
  /// marked. What the page says over it is all there is to hear. Nil without their times, and where no
  /// night will ever be seen.
  func firstWeekChart() -> Chart? {
    let weekday = now.night.weekday(in: now.calendar)
    guard let hours = now.usual?.byWeekday[weekday],
      now.facts.value(.sleepTracked, at: now.now) != false
    else { return nil }
    // The nights Sunday's review will show, so the days stay where they are all week.
    let sunday = now.night.adding((8 - weekday) % 7, in: now.calendar)
    return Chart(
      .dots,
      marks: (-7..<0).map { Chart.Mark(day(sunday.adding($0, in: now.calendar)), from: nil) },
      lines: lines(covering: [hours.lock, hours.unlock].map(afterNoon), atMost: 4),
      spoken: Phrase(""))
  }

  private func day(_ night: Night) -> Phrase {
    let name = Format.weekday(now.date(of: night), in: now.calendar)
    return Phrase(String(name.prefix(1)), spoken: name)
  }

  /// An hour apart or more, at least three, around everything marked.
  private func lines(covering values: [Int], atMost: Int? = nil) -> [Chart.Line] {
    guard let low = values.min(), let high = values.max() else { return [] }
    var from = low / 60
    var to = (high + 59) / 60
    while to - from < 2 {
      to += 1
      if to - from < 2 { from -= 1 }
    }
    // A tall chart of whole nights takes one line more where the hours divide into it.
    let step = max(1, atMost.map { (to - from + $0 - 2) / ($0 - 1) } ?? (to - from + 2) / 4)
    // The last line is at or below the lowest mark.
    let last = atMost == nil ? to : from + (to - from + step - 1) / step * step
    return stride(from: from, through: last, by: step).map { hour in
      let time = TimeOfDay(minutes: (hour * 60 + 720) % 1440)
      return Chart.Line(at: hour * 60, Phrase(Format.time(time, .short)))
    }
  }
}
