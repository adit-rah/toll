import PhoneTestDevice
import Start
import StartDevice

/// What the new app does as it starts, before anything is on screen.
@MainActor
public enum NextLaunch {
  private static var starter: Starter?

  /// `places` stops watching every place, from the one object that may.
  public static func resume(places: @escaping @Sendable () async -> Bool) {
    PhoneTestLaunch.resume()
    starter = Starter(PhoneStart(places: places))
    Task { await parts() }
  }

  /// The one set of parts for the screens. Also asked at every return to the front, so that
  /// whatever could not be started the last time is tried again.
  @discardableResult
  public static func parts() async -> Started? { await starter?.start() }
}
