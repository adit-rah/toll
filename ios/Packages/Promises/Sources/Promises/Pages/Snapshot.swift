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
  public var nights: [NightRecord]
  public var plan: Plan?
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
  /// What iPhone has said yes to. A missing one hasn't been asked, or can't be known.
  public var allowed: [SystemQuestion: Bool]
  /// What single features keep for themselves: tests, the shop's shelf, the home screen's order.
  public var own: OwnState

  public init(
    now: Date, calendar: Calendar, lock: LockStatus, usual: UsualHours? = nil,
    rules: NightRules = .init(), daytime: [DaytimeLock] = [], nights: [NightRecord] = [],
    plan: Plan? = nil, tonight: Tonight? = nil, offer: PlanOffer? = nil,
    holdingStill: HoldingStill? = nil, planHistory: [PlanEvent] = [], situation: Situation = [],
    facts: Facts = .init(), tasks: [TomorrowsTask] = [], window: WindowID = .rooftops,
    sky: SkyPlace,
    friends: [Friend] = [], myLook: WindowLook? = nil, allowed: [SystemQuestion: Bool] = [:],
    own: OwnState = .init()
  ) {
    self.now = now
    self.calendar = calendar
    self.lock = lock
    self.usual = usual
    self.rules = rules
    self.daytime = daytime
    self.nights = nights
    self.plan = plan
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
    self.allowed = allowed
    self.own = own
  }

  public var night: Night { Night(containing: now, in: calendar) }
}
