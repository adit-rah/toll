import Foundation

/// Everything a page, a widget or a message may read, at one moment. Whoever draws it makes a new one;
/// nobody holds on to an old one, and nobody asks the clock.
public struct Snapshot: Sendable {
  public var now: Date
  public var calendar: Calendar
  public var lock: LockStatus
  /// What the lock would answer to a command now, changing nothing. Nil when nobody can be asked.
  public var would: (@Sendable (LockCommand) -> LockAnswer)?
  public var usual: UsualHours?
  public var rules: NightRules
  public var daytime: [DaytimeLock]
  /// The places someone set, as they are now. Where they are is never here.
  public var places: [PlaceNow]
  /// The lock's newest. For more than a few weeks back, `past`.
  public var nights: [NightRecord]
  /// Every night in turn, oldest first, from the first one known to the last one that's over.
  public var past: [PastNight]
  public var planState: PlanState
  /// The plan when it's here. Nil says nothing about why: ask `planState` before saying there's none.
  /// Its lines are for the night that's going on, until apps unlock. From then on, for the evening
  /// ahead. `Snapshot.tonightsNight` says which. The morning just had is read with `morning(_:)`.
  public var plan: Plan? {
    get { if case .here(let plan) = planState { plan } else { nil } }
    set { planState = newValue.map(PlanState.here) ?? .notMade }
  }
  /// The plan's lines for the night that's going on, until apps unlock. From then on, for the evening
  /// ahead. `Snapshot.tonightsNight` says which. The morning just had is read with `morning(_:)`.
  public var tonight: Tonight?
  public var offer: PlanOffer?
  public var holdingStill: HoldingStill?
  public var planHistory: [PlanEvent]
  public var situation: Situation
  public var facts: Facts
  public var tasks: [TomorrowsTask]
  /// Tonight's free time, as they've changed it. It never runs past the lock. Nil when there's none,
  /// or nobody has worked it out, so no page says there's none.
  public var freeTime: DateInterval?
  /// The last one that's over, while it's still to be asked how it went.
  public var lastFreeTime: DateInterval?
  /// Off once they've said not to ask how free time went. Nil until that's been worked out.
  public var asksAboutFreeTime: Bool?
  public var window: WindowID
  public var sky: SkyPlace
  public var friends: [Friend]
  public var myLook: WindowLook?
  /// All that the Friends pages are given.
  public var friendsNow: FriendsNow
  /// What iPhone has said yes to. A missing one hasn't been asked, or can't be known.
  public var allowed: [SystemQuestion: Bool]
  /// What single features keep for themselves: tests, the shop's shelf, the home screen's order.
  public var own: OwnState
  /// How "Delete everything" went, until it's done with. Nil when nothing was asked.
  public var deletion: Deletion?
  /// What went wrong with the app itself. Nil when there's nothing to tell.
  /// A home is saved. Where it is stays with the lock.
  public var hasHome = false
  public var snag: Snag?
  /// What there is to say now: never at night, never twice in a day for one fault. Nil when there's
  /// nothing to say now, which doesn't mean nothing went wrong. `snag` is what the report shows.
  public var snagToTell: Snag.What?

  public init(
    now: Date, calendar: Calendar, lock: LockStatus, usual: UsualHours? = nil,
    rules: NightRules = .init(), daytime: [DaytimeLock] = [], nights: [NightRecord] = [],
    past: [PastNight] = [], plan: Plan? = nil, tonight: Tonight? = nil, offer: PlanOffer? = nil,
    holdingStill: HoldingStill? = nil, planHistory: [PlanEvent] = [], situation: Situation = [],
    facts: Facts = .init(), tasks: [TomorrowsTask] = [], window: WindowID = .rooftops,
    sky: SkyPlace,
    friends: [Friend] = [], myLook: WindowLook? = nil, allowed: [SystemQuestion: Bool] = [:],
    own: OwnState = .init(), planState: PlanState? = nil, deletion: Deletion? = nil,
    friendsNow: FriendsNow = .init(), places: [PlaceNow] = [],
    would: (@Sendable (LockCommand) -> LockAnswer)? = nil, snag: Snag? = nil,
    freeTime: DateInterval? = nil, lastFreeTime: DateInterval? = nil, snagToTell: Snag.What? = nil
  ) {
    self.snagToTell = snagToTell
    self.would = would
    self.snag = snag
    self.freeTime = freeTime
    self.lastFreeTime = lastFreeTime
    self.now = now
    self.calendar = calendar
    self.lock = lock
    self.usual = usual
    self.rules = rules
    self.daytime = daytime
    self.places = places
    self.nights = nights
    self.past = past
    self.planState = planState ?? plan.map(PlanState.here) ?? .notMade
    self.tonight = tonight
    self.offer = offer
    self.holdingStill = holdingStill
    self.planHistory = planHistory
    self.situation = situation
    self.facts = facts
    self.tasks = tasks
    self.window = window
    self.sky = sky
    self.friends = friends
    self.myLook = myLook
    self.friendsNow = friendsNow
    self.allowed = allowed
    self.own = own
    self.deletion = deletion
    self.snag = snag
  }

  public var night: Night { Night(containing: now, in: calendar) }
}

extension Snapshot {
  /// Which night `tonight` is for: the earliest one that hasn't unlocked yet, by the usual times.
  /// Someone who sleeps by day can unlock after noon, so the night before is looked at too.
  public static func tonightsNight(at now: Date, usual: UsualHours?, calendar: Calendar) -> Night {
    let night = Night(containing: now, in: calendar)
    for offset in [-1, 0] {
      let one = night.adding(offset, in: calendar)
      if let hours = usual?.byWeekday[one.weekday(in: calendar)],
        let span = one.span(lock: hours.lock, unlock: hours.unlock, in: calendar), span.unlock > now
      {
        return one
      }
    }
    return night.adding(usual == nil ? 0 : 1, in: calendar)
  }

  /// The wake-up side of a line, such as going outside or the alarm: this morning's while the next
  /// lock is still ahead, else the one in `tonight`. `tonight` turns to the evening ahead when apps
  /// unlock, so this morning is read from the plan.
  public func morning(_ kind: PlanLineKind) -> Tonight.Moment? {
    let ahead = tonight?.lines.first { $0.line.kind == kind }
    guard let tonight, let plan, !lock.isNight,
      let hours = usual?.byWeekday[tonight.night.weekday(in: calendar)],
      let next = tonight.night.date(at: hours.lock, in: calendar), next > now
    else { return ahead }
    let night = tonight.night.adding(-1, in: calendar)
    let lines = night.isWeekend(in: calendar) ? plan.weekend ?? plan.lines : plan.lines
    guard let line = lines.first(where: { $0.kind == kind }), let time = line.time,
      let before = usual?.byWeekday[night.weekday(in: calendar)],
      let at = night.span(lock: before.lock, unlock: time, in: calendar)?.unlock
    else { return ahead }
    return .init(line, at: at)
  }
}
