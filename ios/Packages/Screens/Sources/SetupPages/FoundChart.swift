import Pages
import Promises
import Words

/// The nights the times were worked out from, each from asleep to awake, with the two times at its
/// ends.
extension Setup {
  static func foundChart(_ found: SleepTimes, _ now: Snapshot) -> [Part] {
    guard let nights = now.facts.value(.foundNights, at: now.now), !nights.isEmpty else {
      return []
    }
    func place(_ time: TimeOfDay) -> Int { (time.minutes + 720) % 1440 }
    let marks = nights.map { Chart.Mark(nil, from: place($0.asleep), to: place($0.awake)) }
    // The lines are unnamed: each time is said once, by the series.
    let lines = [found.asleep, found.awake].map { Chart.Line(at: place($0), Phrase("")) }
    let ends = [(shared.fallAsleep, found.asleep), (shared.wakeUp, found.awake)].map {
      Chart.Series($0, value: Phrase(Format.time($1)))
    }
    return [
      .chart(
        Chart(.nights, marks: marks, lines: lines, spoken: words.sleptAround(found), series: ends))
    ]
  }
}
