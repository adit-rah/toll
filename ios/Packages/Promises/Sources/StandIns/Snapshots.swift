import Foundation
import Promises

extension Snapshot {
  /// This person, at a time on one evening's night, with every part standing in. December 23, 2026 is
  /// the night in the pictures.
  public static func standIn(
    _ person: Person = People.losesTrack, at time: TimeOfDay = .init(18, 20),
    night: Night = Night(year: 2026, month: 12, day: 23), state: LockState? = nil,
    offer: PlanOffer? = nil
  ) -> Snapshot {
    let calendar = person.calendar
    let now = night.date(at: time, in: calendar) ?? .distantPast
    let lock = StandInLock(person)
    lock.pretend(state)
    let plan = StandInPlan(person, offer: offer)
    var facts = Facts()
    let source: Source = person.from == .typed ? .told : .measured(nights: 28)
    facts[.asleep] = Fact(person.asleep, within: person.spread, source: source, asOf: now)
    facts[.awake] = Fact(person.awake, within: person.spread, source: source, asOf: now)
    return Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      plan: plan.plan(at: now), tonight: plan.tonight(night), offer: plan.offer(at: now),
      holdingStill: plan.holdingStill(at: now), situation: person.situation, facts: facts,
      sky: .toronto, friends: StandInFriends.some(person.friends),
      myLook: .init(window: .rooftops, shape: .panes, frame: .white))
  }
}

extension SkyPlace {
  public static let toronto = SkyPlace(
    city: "Toronto", latitude: 43.65, longitude: -79.38, timeZone: "America/Toronto",
    snowyWinters: true)
}

public enum StandInFriends {
  private static let zones = [
    "America/Toronto", "Europe/London", "Asia/Kolkata", "America/Vancouver", "Asia/Tokyo",
    "Australia/Sydney",
  ]
  private static let windows: [WindowID] = [.openSea, .plainSky, .rooftops]

  public static func some(_ count: Int) -> [Friend] {
    (0..<count).map { n in
      Friend(
        id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(n + 1))),
        name: "Friend \(n + 1)",
        look: .init(
          window: windows[n % 3], shape: WindowLook.Shape.allCases[n % 4],
          frame: WindowLook.Frame.allCases[n % 6]),
        timeZone: zones[n % zones.count], since: Night(year: 2026, month: 12, day: 1))
    }
  }
}

/// A post office in memory: two made-up phones can share one.
public actor StandInPost {
  private var boxes: [String: [SealedNote]] = [:]
  private var passes: [String: Set<WritePass>] = [:]
  public init() {}

  public func open(_ box: BoxAddress) { boxes[box.number] = [] }
  public func allow(_ pass: WritePass, in box: BoxAddress) {
    passes[box.number, default: []].insert(pass)
  }
  public func refuse(_ pass: WritePass, in box: BoxAddress) { passes[box.number]?.remove(pass) }
  public func leave(_ note: SealedNote, in box: BoxAddress, pass: WritePass) throws(PostError) {
    guard note.bytes.count == SealedNote.length else { throw .notANote }
    guard boxes[box.number] != nil else { throw .boxGone }
    guard passes[box.number]?.contains(pass) == true else { throw .refused }
    boxes[box.number]?.append(note)
  }
  public func collect(_ box: BoxAddress) throws(PostError) -> [SealedNote] {
    guard let notes = boxes[box.number] else { throw .boxGone }
    boxes[box.number] = []
    return notes
  }
  public func close(_ box: BoxAddress) {
    boxes[box.number] = nil
    passes[box.number] = nil
  }
}
