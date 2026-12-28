#if os(iOS)
  @preconcurrency import CoreLocation
  import Foundation
  import Promises
  import Start

  /// CoreLocation, for the one place kept. There's one of these, made as the app starts, so that
  /// iPhone's news of coming and going has someone to hear it.
  @MainActor public final class PhonePlaces: NSObject, PlaceSensing, CLLocationManagerDelegate {
    /// iPhone's monitor of this name. The app may open it once.
    public static let name = "home"

    private let manager = CLLocationManager()
    private var opening: Task<CLMonitor, Never>?
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var listening: Task<Void, Never>?
    /// Someone came or went, or changed what iPhone lets the app know.
    public var news: @MainActor () -> Void = {}

    public override init() {
      super.init()
      manager.delegate = self
    }

    /// Hears what iPhone has to say about the place, also what woke the app.
    public func listen() {
      listening = Task { [weak self] in
        guard let monitor = await self?.monitor() else { return }
        do {
          for try await _ in await monitor.events { self?.news() }
        } catch {}
      }
    }

    private func monitor() async -> CLMonitor {
      let task = opening ?? Task { await CLMonitor(Self.name) }
      opening = task
      return await task.value
    }

    public func access() -> PlaceAccess {
      let exact = manager.accuracyAuthorization == .fullAccuracy
      return switch manager.authorizationStatus {
      case .notDetermined: .notAsked
      case .authorizedAlways: exact ? .always : .whileOpen
      case .authorizedWhenInUse: .whileOpen
      case .denied, .restricted: .refused
      @unknown default: .refused
      }
    }

    public func ask(always: Bool) async -> PlaceAccess {
      if manager.authorizationStatus == .notDetermined {
        await withCheckedContinuation { answer in
          waiting.append(answer)
          manager.requestWhenInUseAuthorization()
        }
      }
      // iPhone shows this one when it sees fit, and says nothing when it doesn't.
      if always, manager.authorizationStatus == .authorizedWhenInUse {
        manager.requestAlwaysAuthorization()
      }
      return access()
    }

    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
      Task { @MainActor in
        guard self.manager.authorizationStatus != .notDetermined else { return }
        let held = waiting
        waiting = []
        for answer in held { answer.resume() }
        news()
      }
    }

    public func here(roughly: Bool) async -> (latitude: Double, longitude: Double)? {
      let near = roughly ? 100_000.0 : 100.0
      let found = Task { () -> (Double, Double)? in
        for try await update in CLLocationUpdate.liveUpdates() {
          if let location = update.location, location.horizontalAccuracy >= 0,
            location.horizontalAccuracy <= near
          {
            return (location.coordinate.latitude, location.coordinate.longitude)
          }
          if Task.isCancelled { break }
        }
        return nil
      }
      let limit = Task {
        try await Task.sleep(for: .seconds(15))
        found.cancel()
      }
      defer { limit.cancel() }
      return (try? await found.value) ?? nil
    }

    public func watch(_ place: SavedPlace?) async {
      let monitor = await monitor()
      guard let place else {
        for identifier in await monitor.identifiers { await monitor.remove(identifier) }
        return
      }
      let circle = CLMonitor.CircularGeographicCondition(
        center: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude),
        radius: place.meters)
      let id = place.id.uuidString
      let held = await monitor.record(for: id)?.condition as? CLMonitor.CircularGeographicCondition
      for identifier in await monitor.identifiers where identifier != id {
        await monitor.remove(identifier)
      }
      if held?.center.latitude != circle.center.latitude
        || held?.center.longitude != circle.center.longitude || held?.radius != circle.radius
      {
        await monitor.add(circle, identifier: id)
      }
    }

    public func isInside() async -> Bool? {
      let monitor = await monitor()
      guard let id = await monitor.identifiers.first,
        let state = await monitor.record(for: id)?.lastEvent.state
      else { return nil }
      return switch state {
      case .satisfied: true
      case .unsatisfied: false
      default: nil
      }
    }

    public nonisolated func newID() -> UUID { UUID() }

    /// For "Delete everything".
    public func names() async -> [String] { await monitor().identifiers }
    public func stop(_ named: [String]) async {
      let monitor = await monitor()
      for identifier in named { await monitor.remove(identifier) }
    }
  }
#endif
