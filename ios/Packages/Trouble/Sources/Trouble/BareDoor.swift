import Foundation

/// The little of the lock that works without the app: asked of iPhone, and of no file the app has to
/// read first. Each may take its time, so it's asked away from the page and waited for only so long.
public protocol BareDoor: Sendable {
  func areAppsLocked() -> Bool
  /// What the lock last wrote down has apps shut. Nil when that can't be read.
  func isSavedShut() -> Bool?
  /// The lock's own "It's urgent". Nil when it refused or couldn't.
  func askTheLock(at now: Date) async -> UrgentAnyway.Ended?
  /// Opens every app whatever is broken, and then asks iPhone for the timer that locks them again.
  /// When that is, or nil when iPhone refused it, which takes it a few seconds to be sure of.
  func openAnyway(at now: Date) -> Date?
}

/// "It's urgent" when the app itself can't be trusted to work. The lock is asked first. When it doesn't
/// answer, or apps are still locked after it did, they're opened without it.
public struct UrgentAnyway: Sendable {
  /// How long the lock has, in seconds, and iPhone to say whether apps are locked.
  static let lockHas: TimeInterval = 3
  static let iPhoneHas: TimeInterval = 1.5
  /// Opening without the lock. Apps are open from its start, and the wait is only for what to say.
  static let openingHas: TimeInterval = 6

  private let door: any BareDoor
  private let lockHas: TimeInterval
  private let iPhoneHas: TimeInterval
  private let openingHas: TimeInterval

  public init(_ door: some BareDoor) {
    self.init(
      door, lockHas: Self.lockHas, iPhoneHas: Self.iPhoneHas, openingHas: Self.openingHas)
  }

  init(
    _ door: some BareDoor, lockHas: TimeInterval, iPhoneHas: TimeInterval, openingHas: TimeInterval
  ) {
    self.door = door
    self.lockHas = lockHas
    self.iPhoneHas = iPhoneHas
    self.openingHas = openingHas
  }

  public enum Ended: Sendable, Equatable {
    /// Something is set to lock them again.
    case unlocked
    /// iPhone took no timer.
    case mayNotLock
    /// iPhone didn't answer, so nobody can say.
    case cantTell
  }

  /// Nil when it can't be read, or doesn't answer.
  public func isSavedShut(isolation: isolated (any Actor)? = #isolation) async -> Bool? {
    await atMost(iPhoneHas) { [door] in door.isSavedShut() } ?? nil
  }

  /// Nil when iPhone doesn't answer.
  public func areAppsLocked(isolation: isolated (any Actor)? = #isolation) async -> Bool? {
    await atMost(iPhoneHas) { [door] in door.areAppsLocked() }
  }

  public func open(at now: Date, isolation: isolated (any Actor)? = #isolation) async -> Ended {
    let said = await atMost(lockHas, waiting: { [door] in await door.askTheLock(at: now) })
    // What it says isn't enough: what counts is whether apps are open. If they are, whatever it said,
    // there's nothing more to do.
    if await areAppsLocked() == false { return (said ?? nil) ?? .unlocked }
    let opened = await atMost(openingHas) { [door] in door.openAnyway(at: now) }
    guard let opened else { return .cantTell }
    return opened == nil ? .mayNotLock : .unlocked
  }
}
