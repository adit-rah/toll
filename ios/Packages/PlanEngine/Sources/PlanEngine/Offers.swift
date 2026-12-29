import Foundation
import Promises

/// Which change is offered now, if any. One at a time, in the order they're offered, and it stays an
/// offer until someone says yes.
enum Offers {
  /// While one of these holds nothing is suggested.
  static let silencing: Situation = [
    .justTheLock, .healthCaution, .newBaby, .hardTime, .ill, .away, .shifts, .somethingBig,
    .ramadan,
  ]

  static func now(_ moment: Moment) -> PlanOffer? { tonight(moment) ?? weekly(moment) }

  /// The one of several that's offered first: the order the changes are listed in.
  static func first(of changes: [PlanChange]) -> PlanChange? {
    changes.min { rank($0) < rank($1) }
  }

  static func rank(_ change: PlanChange) -> Int {
    switch change {
    case .lateEvent: 0
    case .earlyStart: 1
    case .clocksChange: 2
    case .goBack: 3
    case .lockLater: 4
    case .oneWeekday: 5
    case .weekends: 6
    case .lockSooner, .earlier: 7
    case .steadyMornings: 8
    }
  }

  static func offer(_ change: PlanChange, for night: Night, ends: Date) -> PlanOffer {
    PlanOffer(id: id(change, night), change: change, ends: ends)
  }

  /// The same change in the same week has the same id, however often it's asked for.
  private static func id(_ change: PlanChange, _ night: Night) -> UUID {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    encoder.dateEncodingStrategy = .secondsSince1970
    let body = (try? encoder.encode(change)) ?? Data()
    let text = "\(night.year)-\(night.month)-\(night.day)|" + String(decoding: body, as: UTF8.self)
    func hash(_ seed: UInt64) -> UInt64 {
      text.utf8.reduce(seed) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
    }
    let a = hash(0xcbf2_9ce4_8422_2325).bigEndian
    let b = hash(0x8422_2325_cbf2_9ce4).bigEndian
    let bytes = withUnsafeBytes(of: (a, b)) { Array($0) }
    return UUID(
      uuid: (
        bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7], bytes[8],
        bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]
      ))
  }

  static func recent(_ night: Night?, within nights: Int, of now: Night) -> Bool {
    night.map { Clock.nights(from: $0, to: now) < nights } ?? false
  }
}
