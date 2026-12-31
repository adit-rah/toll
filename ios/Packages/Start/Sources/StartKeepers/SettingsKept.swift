import Foundation
import Promises
import SettingsPages

/// What `SettingsPart` keeps. A field added later has to be optional, so that an older file still opens.
public struct SettingsKept: Codable, Sendable, Equatable {
  public struct Said: Codable, Sendable, Equatable {
    public var value: KnownValue
    public var at: Date

    public init(value: KnownValue, at: Date) {
      self.value = value
      self.at = at
    }
  }

  public var home: HomeOrder?
  /// The night whose evening they said they'd be back for.
  public var back: Night?
  /// A question's id, and the answers. Never the two about their health.
  public var told: [String: [String]] = [:]
  /// Facts corrected by hand, by their names.
  public var said: [String: Said] = [:]
  /// When a fact was deleted. It isn't shown again that day, whoever finds it.
  public var forgotten: [String: Date] = [:]
  public var sky: SkyPlace?
  /// The last locked night that the old plan has been offered back after.
  public var pickUpSaid: Night?

  public init() {}

  func show(in snapshot: inout Snapshot) {
    let (now, calendar) = (snapshot.now, snapshot.calendar)
    // Their own city, for as long as the phone keeps its time. Somewhere else the sky is that place's:
    // it stood still at the evening they had flown away from.
    if let sky, let zone = TimeZone(identifier: sky.timeZone),
      zone.secondsFromGMT(for: now) == calendar.timeZone.secondsFromGMT(for: now)
    {
      snapshot.sky = sky
    }
    for (name, at) in forgotten where calendar.isDate(at, inSameDayAs: now) {
      snapshot.facts.delete(name)
    }
    for (name, said) in said {
      let ends =
        Self.endsThatDay.contains(name)
        ? calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: said.at)) : nil
      if let ends, now >= ends { continue }
      func fact<V>(_ value: V) -> Fact<V> { Fact(value, source: .told, asOf: said.at, ends: ends) }
      switch said.value {
      case .time(let time): snapshot.facts[FactKey<TimeOfDay>(name)] = fact(time)
      case .yes(let yes): snapshot.facts[FactKey<Bool>(name)] = fact(yes)
      case .day(let night) where night >= snapshot.night:
        snapshot.facts[FactKey<Night>(name)] = fact(night)
      case .day, .sky: break
      }
    }
  }

  /// About one day only.
  private static let endsThatDay: Set<String> = ["outside.today", "tomorrow.firstStart"]
}
