import Foundation

/// What the application layer needs from outside (docs/architecture.md). Adapters implement these:
/// the App Group file, ManagedSettings, DeviceActivity, the transition log. Tests use fakes.
public protocol StatePort: Sendable {
  func load() -> DuskState
  /// Read, change and write as one step, so two processes never interleave. `body` is told first
  /// whether its change will be saved. Nil when the state couldn't be read at all, such as before
  /// the first unlock after a restart: `body` didn't run. `written` runs after the write (or, read
  /// only, after none), still holding the file's lock, with what `body` returned and what was
  /// done: what must follow the file in the same order as other processes' writes (D142).
  func update<T>(
    _ body: (inout DuskState, StateAccess) -> T, written: (T, StateAccess) -> Void
  ) -> Stored<T>?
}

extension StatePort {
  func update<T>(_ body: (inout DuskState, StateAccess) -> T) -> Stored<T>? {
    update(body, written: { _, _ in })
  }

  func update<T>(_ body: (inout DuskState) -> T) -> Stored<T>? {
    update({ state, _ in body(&state) }, written: { _, _ in })
  }
}

/// What `StatePort.update` did with the change.
public enum StateAccess: Sendable, Equatable {
  case saved
  /// Read but not written: a newer build's file this one mustn't write (`DuskState.minReader`),
  /// or one that couldn't be kept aside first.
  case readOnly
}

public struct Stored<T> {
  public var value: T
  public var access: StateAccess
}

extension Stored: Sendable where T: Sendable {}

public protocol ShieldPort: Sendable {
  func apply(_ plan: ShieldPlan)
}

public protocol SchedulePort: Sendable {
  /// Makes DeviceActivity monitor exactly these windows and a sweep after each: starts what it
  /// lacks or has differently, stops the rest, and leaves the others alone. `WindowsFile` keeps
  /// the hours with their days: both lists while it works, these alone once it has (D149).
  func monitor(hours: WeeklySchedule) throws
  /// The hours DeviceActivity monitors now, for a wake that can't read the state (B-4, D130):
  /// the windows from their names, else from `WindowsFile`, with the file's days (D149). Nil when
  /// neither can be read.
  func registeredHours() -> WeeklySchedule?
  func startDoor(_ door: Door, config: TollConfig) throws
  func stopDoor()
  /// The daily wake at the week's turn (#127): starts it, or stops it when nil. Called on every
  /// saved reconcile, so it changes only what differs.
  func monitor(turn: TimeWindow?)
}

public protocol LogPort: Sendable {
  func append(_ line: Transition)
}
