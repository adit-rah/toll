import Foundation

/// Everything a page, a widget or a message may read, at one moment. Whoever draws it makes a new one;
/// nobody holds on to an old one, and nobody asks the clock.
public struct Snapshot: Sendable {
  public var now: Date
  public var calendar: Calendar
  public var lock: LockStatus
  public var usual: UsualHours?
  public var rules: NightRules
  public var daytime: [DaytimeLock]
  /// The lock's newest. For more than a few weeks back, `past`.
  public var nights: [NightRecord]
  /// Every night in turn, oldest first, from the first one known to the last one that's over.
  public var past: [PastNight]
  public var planState: PlanState
  /// The plan when it's here. Nil says nothing about why: ask `planState` before saying there's none.
  public var plan: Plan? {
    get { if case .here(let plan) = planState { plan } else { nil } }
    set { planState = newValue.map(PlanState.here) ?? .notMade }
  }
  public var tonight: Tonight?
  public var offer: PlanOffer?
  public var holdingStill: HoldingStill?
  public var planHistory: [PlanEvent]
  public var situation: Situation
  public var facts: Facts
  public var tasks: [TomorrowsTask]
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
  public var snag: Snag?

  public init(
    now: Date, calendar: Calendar, lock: LockStatus, usual: UsualHours? = nil,
    rules: NightRules = .init(), daytime: [DaytimeLock] = [], nights: [NightRecord] = [],
    past: [PastNight] = [], plan: Plan? = nil, tonight: Tonight? = nil, offer: PlanOffer? = nil,
    holdingStill: HoldingStill? = nil, planHistory: [PlanEvent] = [], situation: Situation = [],
    facts: Facts = .init(), tasks: [TomorrowsTask] = [], window: WindowID = .rooftops,
    sky: SkyPlace,
    friends: [Friend] = [], myLook: WindowLook? = nil, allowed: [SystemQuestion: Bool] = [:],
    own: OwnState = .init(), planState: PlanState? = nil, deletion: Deletion? = nil,
    friendsNow: FriendsNow = .init(), snag: Snag? = nil
  ) {
    self.now = now
    self.calendar = calendar
    self.lock = lock
    self.usual = usual
    self.rules = rules
    self.daytime = daytime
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
