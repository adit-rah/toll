import Foundation

/// What must happen outside the state after a reconcile (docs/architecture.md). Data, not calls: the
/// coordinator hands each part to its port, and tests read it.
public struct Effects: Hashable, Sendable {
  /// Always present: reconcile decides the whole shield every time (B-5).
  public var shield: ShieldPlan
  /// The hours to monitor, one rule per window with the days it starts on, set when they changed
  /// and at the app's launch and foreground; the adapter changes only what DeviceActivity has
  /// differently, and keeps the days in `windows.json` (D149).
  public var hours: WeeklySchedule?
  public var door: DoorSchedulePlan?
  /// The monitor's daily wake at the week's turn (#127), or nil to have none. Decided every time,
  /// like the shield: the adapter compares it with what DeviceActivity has.
  public var turn: TimeWindow?
  /// The places the app should be watching; the region adapter compares and changes only what differs.
  public var places: [Place]
  public var log: Transition?

  public init(
    shield: ShieldPlan, hours: WeeklySchedule? = nil, door: DoorSchedulePlan? = nil,
    turn: TimeWindow? = nil, places: [Place] = [], log: Transition? = nil
  ) {
    self.shield = shield
    self.hours = hours
    self.door = door
    self.turn = turn
    self.places = places
    self.log = log
  }

  /// The hours' windows, one DeviceActivity schedule each.
  public var windows: [TimeWindow]? { hours?.windows }
}

/// The shield as a whole, one store a block (D136): each block's selection at its place in
/// `DuskState.blocks`, nil where that block isn't on or its pause is open. The adapter clears every
/// store past the end.
public struct ShieldPlan: Hashable, Sendable {
  public var stores: [Data?]
  /// Beside each store, the apps its block keeps open inside its categories (D140); empty when
  /// no block shielding now keeps any.
  public var keptOpen: [Data?]

  public init(stores: [Data?], keptOpen: [Data?] = []) {
    self.stores = stores
    self.keptOpen = keptOpen
  }

  /// The apps kept open beside store `index`, if any.
  public func keptOpen(_ index: Int) -> Data? {
    keptOpen.indices.contains(index) ? keptOpen[index] : nil
  }

  public static let off = ShieldPlan(stores: [])
  /// What shields now, in store order.
  public var selections: [Data] { stores.compactMap { $0 } }
  public var isOff: Bool { selections.isEmpty }
}

public enum DoorSchedulePlan: Hashable, Sendable {
  case start(Door)
  case stop
}
