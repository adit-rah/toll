import Foundation
import PhoneTestDevice
import SavedFilesDevice
import StandIns
import Start
import StartDevice

/// What the new app does as it starts, before anything is on screen.
@MainActor
public enum NextLaunch {
  private static var starter: Starter?
  private static var phone: PhoneStart?

  /// Only the app loads the lock, so it brings it.
  public static func resume(lock: AppLock) {
    PhoneTestLaunch.resume()
    let phone = PhoneStart(lock: lock)
    self.phone = phone
    starter = Starter(phone)
    Task { await parts() }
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

  /// The one set of parts for the screens. Also asked at every return to the front, so that
  /// whatever could not be started the last time is tried again.
  @discardableResult
  public static func parts() async -> Started? { await starter?.start() }
}
