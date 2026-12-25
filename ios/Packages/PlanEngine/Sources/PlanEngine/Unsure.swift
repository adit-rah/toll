import Foundation
import Promises

/// Something the file held that can't be read any more, and that isn't safe to take as never said. While
/// there is any, nothing is offered. Each goes once they've said it again.
enum Unsure: String, Codable, Sendable, CaseIterable {
  case keepsUp = "answers.keepsUp"
  case troubleOften = "answers.troubleOften"
  case health = "answers.health"
  case sleepyByDay = "answers.sleepyByDay"
  case justTheLock = "answers.justTheLock"
  case under18 = "answers.under18"
  case sleepsInDay = "answers.sleepsInDay"
  case situations
  /// Whether they said yes to lying awake longer. It holds back earlier nights and nothing else, and
  /// the question comes back by itself.
  case awake = "waits.awake"
  // These have a value that's safe whatever was there, and are gone at the next look.
  case awakeStops = "answers.awakeStops"
  case wentBack = "moves.wentBack"
  case typed, lockTimes, started, since, forgotLast, forgotAt

  /// Everything a field of the file can say, when all of it is gone.
  static func names(in lost: Set<String>) -> Set<Unsure> {
    Set(
      allCases.filter { one in
        lost.contains { $0 == one.rawValue || one.rawValue.hasPrefix($0 + ".") }
      })
  }

  /// What asks for it again.
  var question: PlanQuestion? {
    switch self {
    case .keepsUp: .keepsUp
    case .troubleOften: .troubleHowOften
    case .health: .health
    case .sleepyByDay: .healthSigns
    case .justTheLock: .justTheLock
    case .under18: .under18
    case .sleepsInDay: .sleepsInDay
    case .situations, .awakeStops, .awake, .wentBack, .typed, .lockTimes, .started, .since,
      .forgotLast, .forgotAt:
      nil
    }
  }

  init?(answeredBy question: PlanQuestion) {
    guard let known = Self.allCases.first(where: { $0.question == question }) else { return nil }
    self = known
  }
}

extension State {
  /// For what can't be asked again: the value that offers less, says less or moves nothing.
  mutating func takeSafeValues(
    at now: Date, on night: Night, hours: UsualHours?, in calendar: Calendar
  ) {
    for one in unsure.sorted(by: { $0.rawValue < $1.rawValue }) {
      switch one {
      case .keepsUp, .troubleOften, .health, .sleepyByDay, .justTheLock, .under18, .sleepsInDay,
        .situations, .awake:
        continue
      case .awakeStops: answers.awakeStops = true
      case .wentBack: moves.wentBack = true
      // The lock has their hours, and keeps them.
      case .typed, .lockTimes:
        guard let hours = lockTimes ?? hours else { continue }
        lockTimes = hours
      case .started:
        started = history.first { $0.isStart }.map { Night(containing: $0.at, in: calendar) }
      case .since: since = night
      case .forgotLast: forgotLast = night
      case .forgotAt: forgotAt = now
      }
      unsure.remove(one)
    }
  }
}

extension PlanEvent {
  fileprivate var isStart: Bool { if case .started = what { true } else { false } }
}
