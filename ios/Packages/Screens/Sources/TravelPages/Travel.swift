import Foundation
import Pages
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
    guard now.hasNewZoneToSay else {
      return Page(id, .above, wayOut: .close, title: words.changedZone)
    }
    // Nobody who gets no suggestions is told when they start again.
    let lead = now.situation.isDisjoint(with: quiet) ? words.movedAndWaiting : words.moved
    // A time is promised only when a lock is coming.
    let title = nextLock(now).map {
      words.lockThere(Format.time($0), in: place(now.calendar.timeZone))
    }
    // OK is the only way off, so that what's been read is remembered.
    return Page(
      id, .above, wayOut: nil, title: title ?? words.changedZone, lead: lead,
      main: PageButton("ok", words.shared.ok, .main),
      others: title == nil
        ? [] : [PageButton("change", words.shared.changeTheTimes, .outline)])
  }

  private static let quiet: Situation = [
    .justTheLock, .troubleSleeping, .healthCaution, .newBaby, .hardTime, .ill, .away, .shifts,
    .somethingBig, .ramadan,
  ]

  private static func nextLock(_ now: Snapshot) -> TimeOfDay? {
    switch now.lock.state {
    case .notSetUp, .paused, .broken, .away: return nil
    default: break
    }
    // The lock says what's next. A daytime lock coming first leaves the night's in `span`.
    let next = now.lock.next.flatMap { $0.daytime == nil ? $0.starts : nil } ?? now.lock.span?.lock
    return next.map {
      let parts = now.calendar.dateComponents([.hour, .minute], from: $0)
      return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
    }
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
    guard let said = now.newZone, let command = try? OwnCommand(OwnState.travelPart, said)
    else { return [] }
    return [.send(.own(command))]
  }
}

extension PageID {
  public static let newZone = PageID("new-zone")
}

/// A change of clock they've been told of: the night of it, and where they'd got to. Two flights
/// can land on one night.
public struct ZoneSaid: Codable, Sendable, Equatable {
  public let night: Night
  public let zone: String

  public init(night: Night, zone: String) {
    self.night = night
    self.zone = zone
  }
}

extension OwnKey where Value == ZoneSaid {
  static var zoneSaid: Self { .init("zoneSaid") }
}

extension OwnState {
  public static let travelPart = "zoneSaid"

  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepZone(_ command: OwnCommand) -> Bool {
    guard let said = command.read(as: ZoneSaid.self, for: Self.travelPart) else { return false }
    self[.zoneSaid] = said
    return true
  }
}

extension Snapshot {
  /// There's a new clock they haven't been told about. Whoever opens pages reads this.
  public var hasNewZoneToSay: Bool {
    guard let newZone else { return false }
    return own[.zoneSaid] != newZone
  }

  public var newZone: ZoneSaid? {
    facts.value(.zoneChanged, at: now).map {
      ZoneSaid(night: $0, zone: calendar.timeZone.identifier)
    }
  }
}
