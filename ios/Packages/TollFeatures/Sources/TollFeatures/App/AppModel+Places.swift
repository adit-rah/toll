import Foundation
import TollCore
import TollData

/// The place watch (D10, D98) and the location mode it follows.
extension AppModel {
  /// Opens the place watch once the person has given Always, the only grant that lets region events
  /// reach a closed app (D10). Its location session and monitor, opened earlier, make iOS ask for
  /// location at launch, before Set home has said why. Below Always, blocks run on their hours (D37).
  func watchPlaces() {
    #if DEBUG
      // A demo's simulated Always would open the real watch, and iOS would prompt over the screen.
      if DemoScenario.current != nil { return }
    #endif
    guard !watchingPlaces, locationAccess.state == .always else { return }
    watchingPlaces = true
    Task {
      await PlaceMonitor.shared.watch { [weak self] place, presence in
        await self?.heard(place, presence)
      }
    }
  }

  /// Always given after being short of it (D153): the places iOS kept unwatched are added afresh,
  /// then the state says so. Kept in the state file, so if Dusk is closed first the next launch
  /// does it; one at a time.
  func renewPlacesIfDue() async {
    guard watchingPlaces, !renewingPlaces, PlaceRefill.renewalDue(state) else { return }
    renewingPlaces = true
    defer { renewingPlaces = false }
    await PlaceMonitor.shared.renew(PlaceRefill.watched(state))
    send(.permission, [.placesRenewed])
  }

  /// Region events reach a closed app only with Always and Precise (decisions D10); anything less and
  /// every block runs on its hours alone (D37). Not asked yet leaves it as it was.
  static func locationMode(_ location: LocationAccess.State) -> LocationMode? {
    switch location {
    case .always: .places
    case .whileUsing, .denied, .approximate: .scheduleOnly
    case .notDetermined: nil
    }
  }
}
