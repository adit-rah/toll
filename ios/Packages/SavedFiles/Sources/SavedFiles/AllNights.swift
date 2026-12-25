import Foundation
import Promises

/// Every night there ever was a record of. The lock keeps only its newest, because the part of it that
/// runs by itself has to load them each time.
public struct AllNights: Codable, Sendable, Equatable {
  /// Oldest first, each night once.
  public private(set) var records: [NightRecord] = []
  /// Written down before they were over.
  private var goingOn: Set<Night> = []
  /// The earlier app's nights are in here, all of them.
  var hasEarlier = false

  public init() {}

  /// Adding the same nights again changes nothing. One that was still going on is replaced. One that was
  /// over only gives way to a record that knows more, such as after the lock has lost its own file.
  mutating func add(_ new: [NightRecord], at now: Date, in calendar: Calendar) {
    let tonight = Night(containing: now, in: calendar)
    var all = Dictionary(records.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
    // A clock that was wrong once can have named a night that hasn't been.
    for record in new where record.night <= tonight {
      let night = record.night
      if let held = all[night], !goingOn.contains(night), !record.knowsMore(than: held) { continue }
      all[night] = record
      let isOver = record.planned.map { $0.unlock <= now } ?? (night < tonight)
      if isOver { goingOn.remove(night) } else { goingOn.insert(night) }
    }
    records = all.values.sorted { $0.night < $1.night }
  }

  /// Nights that can be read and can't have been. A day that's only ahead of the clock stays.
  mutating func leaveOutTheImpossible() -> Set<String> {
    let real = records.filter(\.canBeTrue)
    guard real.count < records.count else { return [] }
    records = real
    return ["records"]
  }

  /// The last `count` nights that are over, oldest first, starting no earlier than the first one known.
  /// One that nobody wrote down is in its place, not known.
  public func past(_ count: Int, at now: Date, in calendar: Calendar) -> [PastNight] {
    guard let first = records.first?.night else { return [] }
    let known = Dictionary(records.map { ($0.night, $0) }, uniquingKeysWith: { first, _ in first })
    let tonight = Night(containing: now, in: calendar)
    let isOver = known[tonight] != nil && !goingOn.contains(tonight)
    var night = isOver ? tonight : tonight.adding(-1, in: calendar)
    var past: [PastNight] = []
    while past.count < count, night >= first {
      past.append(PastNight(night, known[night]))
      night = night.adding(-1, in: calendar)
    }
    return past.reversed()
  }
}

extension NightRecord {
  fileprivate var canBeTrue: Bool {
    let moments = unlockedAt + [planned?.lock, planned?.unlock, firstUse].compactMap(\.self)
    let lasts = planned.map { $0.unlock.timeIntervalSince($0.lock) } ?? 0
    return Numbers.years.contains(night.year) && (1...12).contains(night.month)
      && (1...31).contains(night.day) && moments.allSatisfy(Numbers.moments.contains)
      && (0...Numbers.longestLock).contains(lasts) && unlocks >= 0 && urgent >= 0
  }

  fileprivate func knowsMore(than other: NightRecord) -> Bool {
    other.known.lexicographicallyPrecedes(known)
  }

  /// How much it says, the most important first.
  private var known: [Int] {
    let began =
      switch start {
      case .onTime, .early, .firstUse, .late: 3
      case .never: 2
      case .notDue: whyNotDue == nil || whyNotDue == .notSetUp ? 1 : 2
      case .cantTell: 0
      }
    return [
      began,
      // Nought is a copy, which never said much.
      version > 0 ? 1 : 0, end == .cantTell ? 0 : 1, planned == nil ? 0 : 1,
      unlockedAt.count + (from == nil ? 0 : 1) + (firstUse == nil ? 0 : 1), unlocks + urgent,
    ]
  }
}
