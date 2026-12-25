import Foundation
import PhoneTestDevice
import SavedFilesDevice
import SleepRecordDevice
import StandIns
import Start
import StartDevice

/// What the new app does as it starts, before anything is on screen.
@MainActor
public enum NextLaunch {
  private static var starter: Starter?
  private static var phone: PhoneStart?

  /// The first three are the places watched, from the one object that may watch them. Only the app
  /// loads the lock, so it brings it.
  public static func resume(
    stopPlaces: @escaping @Sendable () async -> Bool,
    placeNames: @escaping @Sendable () async -> [String]?,
    stopNamed: @escaping @Sendable ([String]) async -> Bool, lock: AppLock, asks: LockAsks
  ) {
    appParts = AppParts(asks)
    PhoneTestLaunch.resume()
    let places = EraseOnPhone.Places(stopAll: stopPlaces, names: placeNames, stop: stopNamed)
    let phone = PhoneStart(places: places, lock: lock)
    self.phone = phone
    starter = Starter(phone)
    Task { await parts() }
  }

  /// Work on the saved files that can wait until the first page has been there for a while.
  public static func tidy(at now: Date) async { await phone?.tidy(at: now) }

  /// Before "Try again" asks for everything anew.
  static func readAgain() { phone?.readAgain() }

  /// One of each for the running app, however often the pages are made again.
  private static var appParts: AppParts?
  static let health = PhoneSleep()

  /// What the app's pages run on. Nil before `resume`.
  static func host(clock: @escaping @Sendable () -> Date) -> (AppHost, DeveloperKeeper)? {
    guard let starter, let parts = appParts else { return nil }
    let phone = phone
    let host = AppHost(
      starter, phone: parts.phone, keepers: parts.keepers, sky: .toronto, clock: clock,
      calendar: { .autoupdatingCurrent },
      past: { phone?.pastNights(at: $0, in: $1) ?? [] }, sleep: health)
    parts.sends.lock = { [weak host] in _ = await host?.carryOut(.send(.lock($0))) }
    return (host, parts.developers)
  }

  /// The phone test's way to the lock and to deleting: the same ones the screens use.
  static let testParts = RealParts(
    lock: { await parts()?.lock },
    erase: { now in
      guard let starter = await starter else { return false }
      let started = await starter.deleteEverything(at: now, in: .autoupdatingCurrent)
      return !started.couldNotDelete
    })

  /// The one set of parts for the screens. Also asked at every return to the front, so that
  /// whatever could not be started the last time is tried again.
  @discardableResult
  public static func parts() async -> Started? { await starter?.start() }
}
