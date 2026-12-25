import Foundation
import PlanPages
import Promises
import Words

/// Said once after landing somewhere with another clock: the times came along.
public enum Travel: Feature {
  public static let pages: [PageID] = [.newZone]

  public struct State: Equatable, Sendable {}

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = TravelWords()
    guard now.hasNewZoneToSay,
      let lock = now.usual?.byWeekday[now.night.weekday(in: now.calendar)]?.lock
    else { return Page(id, .above, wayOut: .close, title: words.changedZone) }
    let title = words.lockThere(Format.time(lock), in: place(now.calendar.timeZone))
    // Nobody who gets no suggestions is told when they start again.
    let quiet = !now.situation.isDisjoint(with: [.justTheLock, .troubleSleeping, .healthCaution])
    return Page(
      id, .above, wayOut: .close, title: title, lead: quiet ? words.moved : words.movedAndWaiting,
      main: PageButton("ok", words.shared.ok, .main),
      others: [PageButton("change", words.shared.changeTheTimes, .outline)])
  }

  /// "Asia/Ho_Chi_Minh" is Ho Chi Minh.
  private static func place(_ zone: TimeZone) -> String {
    (zone.identifier.split(separator: "/").last.map(String.init) ?? zone.identifier)
      .replacingOccurrences(of: "_", with: " ")
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    case .tap("ok"): return seen(now) + [.close]
    case .tap("change"): return seen(now) + [.go(.yourPlan)]
    default: return []
    }
  }

  private static func seen(_ now: Snapshot) -> [PageStep] {
    guard let night = now.facts.value(.zoneChanged, at: now.now),
      let command = try? OwnCommand(OwnState.travelPart, night)
    else { return [] }
    return [.send(.own(command))]
  }
}

extension PageID {
  public static let newZone = PageID("new-zone")
}

/// The night of the last change of clock they've been told of.
extension OwnKey where Value == Night {
  static var zoneSaid: Self { .init("zoneSaid") }
}

extension OwnState {
  public static let travelPart = "zoneSaid"

  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepZone(_ command: OwnCommand) -> Bool {
    guard let night = command.read(as: Night.self, for: Self.travelPart) else { return false }
    self[.zoneSaid] = night
    return true
  }
}

extension Snapshot {
  /// There's a new clock they haven't been told about. Whoever opens pages reads this.
  public var hasNewZoneToSay: Bool {
    guard let night = facts.value(.zoneChanged, at: now) else { return false }
    return own[.zoneSaid] != night
  }
}
