import Foundation

/// How well Dusk did its job (#313, D171): of the nights apps were due to lock, how many locked on
/// time, over the last `TollConfig.record.nights`. Late and missed nights, and ones it can't tell,
/// are always said. Nil with no night due.
public struct LockRecord: Equatable, Sendable {
  public var onTime: Int
  public var late: Int
  public var missed: Int
  public var unknown: Int
  /// The nights looked back over: fewer than the window until there are that many.
  public var span: Int
  public var due: Int { onTime + late + missed }

  /// "26 of 28".
  public var value: String { Copy.LockRecord.value(onTime, of: due) }
  public var detail: String { Copy.LockRecord.detail(nights: span) }
  /// What the value leaves out, worst first; empty when every night locked on time.
  public var lines: [String] {
    [
      missed > 0 ? Copy.LockRecord.missed(missed) : nil,
      late > 0 ? Copy.LockRecord.late(late) : nil,
      unknown > 0 ? Copy.LockRecord.unknown(unknown) : nil,
    ].compactMap { $0 }
  }
  public var spoken: String {
    Copy.LockRecord.spoken(value: value, detail: detail, lines: lines)
  }

  public init?(
    nights past: [PastNight], now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) {
    let window = config.record.nights
    let last = calendar.startOfDay(for: now.addingTimeInterval(-12 * 3600))
    guard let from = calendar.date(byAdding: .day, value: 1 - window, to: last) else { return nil }
    let nights = past.filter { $0.night >= from && $0.night <= last }
    func count(_ outcome: LockOutcome) -> Int { nights.count { $0.outcome == outcome } }
    onTime = count(.onTime)
    late = count(.late)
    missed = count(.missed)
    unknown = count(.unknown)
    guard let first = nights.map(\.night).min(), let newest = nights.map(\.night).max() else {
      return nil
    }
    let days = calendar.dateComponents([.day], from: first, to: newest).day ?? 0
    span = days + 1
    guard due > 0 else { return nil }
  }
}
