import Foundation
import PhoneTestDevice
import Promises
import SavedFilesDevice
import StandIns
import Start
import StartDevice
import WidgetRules
import WidgetsDevice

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
    stopNamed: @escaping @Sendable ([String]) async -> Bool, lock: AppLock
  ) {
    PhoneTestLaunch.resume()
    let places = EraseOnPhone.Places(stopAll: stopPlaces, names: placeNames, stop: stopNamed)
    let phone = PhoneStart(places: places, lock: lock)
    self.phone = phone
    starter = Starter(phone)
    // A widget's button starts the app behind and waits for this.
    WidgetButtons.handle { command, now in await carryOut(command, at: now) }
    Task { await parts() }
  }

  /// A widget's button, through the same doors as the app's own. The lock is asked as soon as the
  /// start has it, whatever else is still being read.
  private static func carryOut(_ command: AppCommand, at now: Date) async -> Tapper.Done {
    if case .lock(let asked) = command, let lock = await parts()?.lock {
      let answer = await lock.send(asked, at: now)
      return Tapper.Done(answer: answer, status: answer.status)
    }
    guard let host = host(clock: { now }) else { return Tapper.Done() }
    await host.refresh()
    _ = await host.carryOut(.send(command))
    return Tapper.Done(status: await parts()?.lock?.status(at: now))
  }

  /// What the real pages run on. Nil before `resume`.
  static func host(clock: @escaping @Sendable () -> Date) -> AppHost? {
    starter.map {
      AppHost(
        $0, phone: PhoneAsking(), sky: .toronto, clock: clock,
        calendar: { .autoupdatingCurrent },
        past: { phone?.pastNights(at: $0, in: $1) ?? [] })
    }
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
