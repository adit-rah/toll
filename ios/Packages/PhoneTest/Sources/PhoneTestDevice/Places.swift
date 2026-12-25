#if os(iOS)
  @preconcurrency import CoreLocation
  import Foundation
  import PhoneTestSharedDevice

  /// Watches one circle round where the phone is. The system holds the circle; no position is
  /// written down here.
  actor Places {
    static let shared = Places()

    private var monitor: CLMonitor?
    private var listening: Task<Void, Never>?
    private var session: CLServiceSession?

    private func open() async -> CLMonitor {
      if let monitor { return monitor }
      let opened = await CLMonitor("phonetest")
      // Another call may have opened one while this waited. Only one per name may be open.
      if let monitor { return monitor }
      monitor = opened
      return opened
    }

    func setHere() async -> String {
      guard
        Bundle.main.object(forInfoDictionaryKey: "NSLocationAlwaysAndWhenInUseUsageDescription")
          != nil
      else { return "This build can't ask for your location." }
      session = CLServiceSession(authorization: .always)
      var found: CLLocation?
      do {
        for try await update in CLLocationUpdate.liveUpdates() {
          if let location = update.location, location.horizontalAccuracy < 60 {
            found = location
            break
          }
          if update.authorizationDenied { break }
        }
      } catch {}
      guard let found else { return "Couldn't tell where you are." }
      let monitor = await open()
      await monitor.add(
        CLMonitor.CircularGeographicCondition(center: found.coordinate, radius: 150),
        identifier: "here", assuming: .satisfied)
      let status = CLLocationManager().authorizationStatus
      let permission = status == .authorizedAlways ? "always" : "while-using"
      Journal.add("place.set", ["permission": permission])
      Journal.keep(true, as: "place")
      await watch()
      return "Watching this place (\(permission)). Swipe the app away and walk."
    }

    /// Called at every launch, so that a launch iPhone makes for a walk is heard.
    func watch() async {
      guard Journal.kept(Bool.self, as: "place") == true, listening == nil else { return }
      if session == nil { session = CLServiceSession(authorization: .always) }
      let monitor = await open()
      listening = Task {
        do {
          for try await event in await monitor.events {
            let closed = Phone.age < 60 ? "1" : "0"
            switch event.state {
            case .satisfied: Journal.add("place.came", ["closed": closed])
            case .unsatisfied: Journal.add("place.left", ["closed": closed])
            default: break
            }
          }
        } catch {}
      }
    }

    func stop() async {
      Journal.keep(Bool?.none, as: "place")
      listening?.cancel()
      listening = nil
      session = nil
      await open().remove("here")
    }
  }
#endif
