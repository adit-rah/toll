import Foundation
import Promises

extension EveningKept {
  /// The week a review looks at and the one before it, for as long as that review can be opened.
  private static let nightsKept = 21

  /// Writes down what this night's free time is coming to. Once it's over it stays as it was, but
  /// for apps having locked sooner than anyone saw.
  mutating func note(_ now: Snapshot) {
    let night = now.night
    let oldest = night.adding(1 - Self.nightsKept, in: now.calendar)
    evenings.removeAll { $0.night < oldest }
    let index = evenings.firstIndex { $0.night == night }
    if index.map({ evenings[$0].ended > now.now }) ?? true {
      if let found = FreeTime.record(now, self) {
        if let index { evenings[index] = found } else { evenings.append(found) }
      } else if let index, now.tonight?.night == night {
        // Taken out of tonight's plan before it was over.
        evenings.remove(at: index)
      }
    }
    for index in evenings.indices {
      guard let past = now.past.first(where: { $0.night == evenings[index].night })?.record,
        case .early(let minutes) = past.start, let planned = past.planned
      else { continue }
      let locked = planned.lock.addingTimeInterval(-Double(minutes) * 60)
      evenings[index].ended = max(evenings[index].from, min(evenings[index].ended, locked))
    }
  }

  /// The evenings that are over.
  func minutes(by now: Date) -> [FreeMinutes] {
    evenings.filter { $0.ended <= now }.map { evening in
      FreeMinutes(
        night: evening.night, minutes: Int(evening.ended.timeIntervalSince(evening.from) / 60),
        well: spent.first { $0.night == evening.night }?.well)
    }
  }
}
