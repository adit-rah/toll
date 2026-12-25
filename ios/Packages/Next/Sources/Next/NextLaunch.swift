import PhoneTestDevice
import SavedFilesDevice
import Start
import StartDevice

/// What the new app does as it starts, before anything is on screen.
@MainActor
public enum NextLaunch {
  private static var starter: Starter?

  /// The three are the places watched, from the one object that may watch them.
  public static func resume(
    stopPlaces: @escaping @Sendable () async -> Bool,
    placeNames: @escaping @Sendable () async -> [String]?,
    stopNamed: @escaping @Sendable ([String]) async -> Bool
  ) {
    PhoneTestLaunch.resume()
    let places = EraseOnPhone.Places(stopAll: stopPlaces, names: placeNames, stop: stopNamed)
    starter = Starter(PhoneStart(places: places))
    Task { await parts() }
  }

  /// The one set of parts for the screens. Also asked at every return to the front, so that
  /// whatever could not be started the last time is tried again.
  @discardableResult
  public static func parts() async -> Started? { await starter?.start() }
}
