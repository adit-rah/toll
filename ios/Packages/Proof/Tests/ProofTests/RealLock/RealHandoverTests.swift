import Foundation
import Promises
import StandIns
import Testing

@testable import Proof

/// "It's urgent" around the moment one lock hands over to the next. The lives meet it by luck, so
/// here every gap and every minute of the tap is tried, and apps stay open for the whole 5 minutes.
@Suite struct RealHandoverTests {
  enum Handover: CaseIterable {
    case nightToDay, dayToNight, dayToDay

    /// The first lock's end, in minutes from midnight.
    var at: Int {
      switch self {
      case .nightToDay: 8 * 60
      case .dayToNight: 23 * 60
      case .dayToDay: 13 * 60
      }
    }
    var night: (lock: Int, unlock: Int) {
      self == .nightToDay ? (23 * 60, at) : (self == .dayToNight ? at : 23 * 60, 7 * 60)
    }
  }

  @Test(arguments: Handover.allCases)
  func urgentKeepsAppsOpenAcrossIt(_ handover: Handover) async throws {
    var found: [String: String] = [:]
    var tries = 0
    var short: [String] = []
    for gap in -5...5 {
      for tap in -5...5 {
        for fault in try await Self.faults(handover, gap: gap, tap: tap) {
          let moment = "gap \(gap) min, tapped at \(tap) min"
          let steps = fault.steps.map { "    \($0)" }.joined(separator: "\n")
          if found[fault.kind] == nil {
            found[fault.kind] = "\(moment): \(fault.what)\n\(steps)"
          }
        }
        tries += 1
        if !(try await Self.faults(handover, gap: gap, tap: tap)).isEmpty {
          short.append("\(gap)/\(tap)")
        }
      }
    }
    #expect(tries == 121)
    let told = found.map { "## \($0.key), \($0.value)" }.sorted().joined(separator: "\n")
    #expect(found.isEmpty, "gap/tap: \(short.joined(separator: " "))\n\(told)")
  }

  /// `gap` is from the first lock's end to the next one's start; `tap` is from the first one's end.
  private static func faults(_ handover: Handover, gap: Int, tap: Int) async throws -> [RealFault] {
    var person = People.all[0]
    person.timeZone = "America/Toronto"
    let phone = RealPhone(person, seed: (gap + 5) * 11 + tap + 5, isBad: false)
    let midnight = try #require(
      person.calendar.date(from: DateComponents(year: 2026, month: 12, day: 7)))
    func at(_ minute: Int) -> Date { midnight.addingTimeInterval(Double(minute) * 60) }
    func time(_ minute: Int) -> TimeOfDay { TimeOfDay(minutes: (minute + 1440) % 1440) }
    func daytime(_ id: UUID, _ from: Int, _ to: Int) async {
      let lock = DaytimeLock(
        id: id, name: "", weekdays: Set(1...7), from: time(from), to: time(to))
      _ = await phone.send(.saveDaytime(lock), at: at(6 * 60))
    }

    let night = handover.night
    let hours = UsualHours(
      every: .init(lock: time(night.lock), unlock: time(night.unlock)))
    _ = phone.status(at: at(5 * 60))
    _ = await phone.send(.setUsual(hours), at: at(5 * 60 + 30))
    let next = handover.at + gap
    switch handover {
    case .nightToDay: await daytime(UUID(), next, next + 40)
    case .dayToNight: await daytime(UUID(), handover.at - 60, handover.at)
    case .dayToDay:
      await daytime(UUID(), handover.at - 60, handover.at)
      await daytime(UUID(), next, next + 40)
    }
    // The night before, for the handover in the morning, comes at its own time.
    let first = handover == .nightToDay ? 1440 : 0
    // A night that starts just before or after a daytime lock ends moves with the gap.
    if handover == .dayToNight {
      let moved = UsualHours(every: .init(lock: time(next), unlock: time(night.unlock)))
      _ = await phone.send(.setUsual(moved), at: at(6 * 60 + 30))
    }
    let tapped = first + handover.at + tap
    for minute in stride(from: 7 * 60, to: tapped, by: 1) { _ = phone.status(at: at(minute)) }
    _ = await phone.send(.unlock(.urgent), at: at(tapped).addingTimeInterval(20))
    for minute in (tapped + 1)...(tapped + 12) { _ = phone.status(at: at(minute)) }
    return phone.faults
  }
}
