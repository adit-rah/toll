import Pages
import Promises
import Words

/// The nights the times were worked out from, each from asleep to awake, with the two times across
/// them.
extension Setup {
  static func foundChart(_ found: SleepTimes, _ now: Snapshot) -> [Part] {
    guard let nights = now.facts.value(.foundNights, at: now.now), !nights.isEmpty else {
      return []
    }
    func place(_ time: TimeOfDay) -> Int { (time.minutes + 720) % 1440 }
    let marks = nights.map { Chart.Mark(nil, from: place($0.asleep), to: place($0.awake)) }
    let lines = [found.asleep, found.awake].map {
      // Unnamed: the two times stand large under the chart, once.
      Chart.Line(at: place($0), Phrase(""))
    }
    return [
      .chart(
        Chart(.nights, marks: marks, lines: lines, spoken: words.sleptAround(found)))
    ]
  }
}
