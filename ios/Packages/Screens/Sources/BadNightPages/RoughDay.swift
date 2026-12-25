import Foundation
import Promises

/// The day after a night someone called bad.
public struct RoughDay: Codable, Sendable, Equatable {
  /// The night it was.
  public let night: Night
  /// They asked for the plan for today on their Home Screen.
  public let onHomeScreen: Bool
  let said: Date

  static let part = "bad-night"
  /// The next morning they said they slept well.
  fileprivate struct Over: Codable {
    let isOver: Bool
  }

  static func over() -> [PageStep] {
    (try? OwnCommand(part, Over(isOver: true))).map { [.send(.own($0))] } ?? []
  }

  /// Until they've slept again. Nobody knows when that is, so the line about driving stays through the
  /// small hours and into the next morning, unless they answer or their sleep was measured.
  func isOn(_ now: Snapshot) -> Bool {
    if now.now < said.addingTimeInterval(Double(Numbers.awakeAtLeast) * 60) { return true }
    let last = BadNight.lastNight(now)
    if night >= last { return true }
    guard night == last.adding(-1, in: now.calendar) else { return false }
    guard let wake = BadNight.lastUp(now)?.wake else {
      return now.calendar.component(.hour, from: now.now) < 12
    }
    if now.now < wake { return true }
    let slept = now.facts.value(.lastNightMinutes, at: now.now)
    return slept == nil
      && now.now < wake.addingTimeInterval(Double(Numbers.morningAfter) * 60)
  }

  func sent() -> [PageStep] {
    (try? OwnCommand(Self.part, self)).map { [.send(.own($0))] } ?? []
  }
}

extension OwnKey where Value == RoughDay {
  public static var roughDay: Self { .init("bad-night") }
}

extension OwnState {
  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepRoughDay(_ command: OwnCommand) -> Bool {
    if command.isRoughDayOver {
      self[.roughDay] = nil
      return true
    }
    guard let day = command.read(as: RoughDay.self, for: RoughDay.part) else { return false }
    self[.roughDay] = day
    return true
  }
}

extension OwnCommand {
  fileprivate var isRoughDayOver: Bool { read(as: RoughDay.Over.self, for: RoughDay.part) != nil }
}
