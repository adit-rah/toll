import Foundation
import Promises

/// When someone usually leaves home. No part keeps it yet, so it's kept here.
public struct LeavingKept: Codable, Sendable, Equatable {
  public var weekday: TimeOfDay?
  public var weekend: TimeOfDay?
  public var differsEveryDay = false

  public init() {}

  /// Whatever another version didn't write is as if it was never answered.
  public init(from decoder: any Decoder) throws {
    let held = try decoder.container(keyedBy: CodingKeys.self)
    weekday = (try? held.decodeIfPresent(TimeOfDay.self, forKey: .weekday)) ?? nil
    weekend = (try? held.decodeIfPresent(TimeOfDay.self, forKey: .weekend)) ?? nil
    differsEveryDay = (try? held.decodeIfPresent(Bool.self, forKey: .differsEveryDay)) ?? false
  }
}

extension OwnKey where Value == LeavingKept {
  static var leaving: Self { .init("leaving") }
}

extension OwnState {
  static let leavingPart = "leaving"

  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepLeaving(_ command: OwnCommand) -> Bool {
    guard let kept = command.read(as: LeavingKept.self, for: Self.leavingPart) else {
      return false
    }
    self[.leaving] = kept
    return true
  }
}

extension LeavingKept {
  /// What the messages read to time the morning. The app adds these to the snapshot.
  public func facts(asOf: Date) -> Facts {
    var facts = Facts()
    if let weekday {
      facts[FactKey<TimeOfDay>("leaves.weekday")] = Fact(weekday, source: .told, asOf: asOf)
    }
    if differsEveryDay {
      facts[FactKey<Bool>("leaves.changes")] = Fact(true, source: .told, asOf: asOf)
    }
    return facts
  }
}

extension OwnState {
  public var leaving: LeavingKept? { self[.leaving] }
}

/// What the plan says about its offer, which only the plan can word. The app puts it in the
/// snapshot while there is one.
public struct OfferSaid: Codable, Sendable, Equatable {
  public var offer: UUID
  public var title: Phrase
  public var detail: Phrase?
  public var accept: Phrase
  public var keep: Phrase

  public init(_ offer: UUID, _ words: OfferWords) {
    self.offer = offer
    title = words.title
    detail = words.detail
    accept = words.accept
    keep = words.keep
  }
}

extension FactKey where Value == [PlanQuestion] {
  /// What the plan is asking just now. The app puts it in the snapshot.
  public static var planAsks: Self { .init("plan.asks") }
}

extension FactKey where Value == OfferSaid {
  public static var offerSaid: Self { .init("plan.offerSaid") }
}
