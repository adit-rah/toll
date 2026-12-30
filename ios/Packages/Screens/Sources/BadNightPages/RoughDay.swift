import Foundation
import Pages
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

  /// Until they've slept again. Nobody knows when that is, so the line about driving stays until the
  /// next usual wake-up, where the phone is by then, that leaves room for a day and a night. Then
  /// through that morning, unless they answer or their sleep was measured.
  public func isOn(_ now: Snapshot) -> Bool {
    let ends = ends(now)
    if now.now < ends { return true }
    return now.facts.value(.lastNightMinutes, at: now.now) == nil
      && now.now < ends.addingTimeInterval(Double(Numbers.morningAfter) * 60)
  }

  private func ends(_ now: Snapshot) -> Date {
    let earliest = said.addingTimeInterval(Double(Numbers.awakeAtLeast) * 60)
    let night = Night(containing: said, in: now.calendar)
    let wakes = (0...3).compactMap { offset -> Date? in
      let night = night.adding(offset, in: now.calendar)
      return now.usual?.nearest(to: night.weekday(in: now.calendar)).flatMap {
        night.span(lock: $0.lock, unlock: $0.unlock, in: now.calendar)?.unlock
      }
    }
    return wakes.first { $0 >= earliest } ?? said.addingTimeInterval(24 * 3600)
  }

  func sent() -> [PageStep] {
    (try? OwnCommand(Self.part, self)).map { [.send(.own($0))] } ?? []
  }

  /// "Well" about another night than this one. On the day they said it, it takes nothing back.
  func isEnded(byWell now: Snapshot) -> Bool {
    night < BadNight.lastNight(now)
      || now.now >= said.addingTimeInterval(Double(Numbers.awakeAtLeast) * 60)
  }
}

extension Snapshot {
  /// Last night was short, or they said it was bad.
  public var isRoughDay: Bool { BadNight.needsWarning(BadNight.State(), self) }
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
