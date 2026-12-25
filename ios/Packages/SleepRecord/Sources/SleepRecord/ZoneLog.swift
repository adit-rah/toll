import Foundation

/// The time zones this iPhone was seen in, and when. Health often doesn't say where a sleep was, and
/// the zone the phone is in today isn't where someone was before a flight.
public struct ZoneLog: Codable, Sendable, Equatable {
  private struct Stay: Codable, Sendable, Equatable {
    let zone: String
    var from: Date
    var seen: Date
  }

  private var stays: [Stay] = []

  public init() {}

  public mutating func saw(_ zone: String, at now: Date) {
    if let last = stays.indices.last, stays[last].zone == zone {
      stays[last].seen = max(stays[last].seen, now)
    } else {
      stays.append(Stay(zone: zone, from: now, seen: now))
    }
    let oldest = now.addingTimeInterval(Double(-(Numbers.keptDays + 5)) * 86_400)
    stays.removeAll { $0.seen < oldest }
    // A long stay says no more of the past than the list of what's kept allows.
    for index in stays.indices { stays[index].from = max(stays[index].from, oldest) }
  }

  /// Nil between two stays: the flight was somewhere in there. Before the first look there's
  /// nothing else to go by than where it was then.
  func zone(at date: Date) -> String? {
    guard let first = stays.first else { return nil }
    if date <= first.seen { return first.zone }
    return stays.last { $0.from <= date && date <= $0.seen }?.zone
  }
}
