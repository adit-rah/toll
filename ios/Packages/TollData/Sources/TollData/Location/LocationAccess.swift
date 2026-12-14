@preconcurrency import CoreLocation
import TollCore

/// Location permission and the one reading setup takes to place home (spec §7 Home, §9).
@MainActor
public final class LocationAccess: NSObject, CLLocationManagerDelegate {
  public enum State: Sendable, Equatable {
    case notDetermined, whileUsing, always, denied
    /// Approximate location: region monitoring does not run at all (decisions D10).
    case approximate
  }

  private let manager = CLLocationManager()
  /// Runs on the main actor whenever the user answers a prompt or changes the setting.
  public var onChange: (() -> Void)?

  override public init() {
    super.init()
    manager.delegate = self
  }

  nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    Task { @MainActor in self.onChange?() }
  }

  #if DEBUG
    /// Demo launches stand in for the user's answer: the simulator's prompt would cover the screen.
    public static var simulated: State?
  #endif

  public var state: State {
    #if DEBUG
      if let simulated = Self.simulated { return simulated }
    #endif
    switch manager.authorizationStatus {
    case .notDetermined: return .notDetermined
    case .denied, .restricted: return .denied
    default:
      if manager.accuracyAuthorization == .reducedAccuracy { return .approximate }
      return manager.authorizationStatus == .authorizedAlways ? .always : .whileUsing
    }
  }

  /// Settings' two switches, read separately for the Location-Off screen.
  public var isAlways: Bool {
    #if DEBUG
      if let simulated = Self.simulated { return simulated == .always }
    #endif
    return manager.authorizationStatus == .authorizedAlways
  }

  public var isPrecise: Bool {
    #if DEBUG
      if let simulated = Self.simulated { return simulated != .approximate }
    #endif
    return manager.accuracyAuthorization == .fullAccuracy
  }

  /// iOS asks for While Using first; Always comes as a second prompt, once (decisions §5 finding 5,
  /// `requestAlways`).
  public func requestWhileUsing() {
    if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
  }

  /// iOS shows the Always prompt once, straight away, after While Using; later calls do nothing,
  /// and only Settings can change it (D153). Kept under the key the home sheet always used.
  public var alwaysAsked: Bool { UserDefaults.standard.bool(forKey: "askedAlways") }

  public func requestAlways() {
    guard manager.authorizationStatus == .authorizedWhenInUse, !alwaysAsked else { return }
    UserDefaults.standard.set(true, forKey: "askedAlways")
    manager.requestAlwaysAuthorization()
  }

  /// Where the user is, to centre a place on.
  public struct Coordinate: Sendable, Equatable {
    public var latitude: Double
    public var longitude: Double
  }

  /// The first fix good enough to centre a region on, or nil after `seconds`: within a third of
  /// the radius, so the region's edge is where the user thinks it is.
  public func here(radiusMeters: Double, within seconds: Double = 20) async -> Coordinate? {
    await here(within: seconds) { _ in radiusMeters / 3 }
  }

  /// Home's fix (D153): accurate enough for its smallest size, loosening to its default after a
  /// wait so a phone indoors isn't stalled (`TollConfig.Home.fixAccuracy`).
  public func here(home: TollConfig.Home, within seconds: Double = 20) async -> Coordinate? {
    await here(within: seconds) { home.fixAccuracy(waited: $0) }
  }

  private func here(
    within seconds: Double, accuracy: @escaping @Sendable (Double) -> Double
  ) async -> Coordinate? {
    await withTaskGroup(of: Coordinate?.self) { group in
      group.addTask { await Self.firstFix(accuracy: accuracy) }
      group.addTask {
        try? await Task.sleep(for: .seconds(seconds))
        return nil
      }
      let first = await group.next() ?? nil
      group.cancelAll()
      return first
    }
  }

  /// The first fix within `accuracy` of the seconds waited so far.
  nonisolated private static func firstFix(
    accuracy: @Sendable (Double) -> Double
  ) async -> Coordinate? {
    let start = Date()
    do {
      for try await update in CLLocationUpdate.liveUpdates() {
        guard let location = update.location, location.horizontalAccuracy >= 0,
          location.horizontalAccuracy <= accuracy(Date().timeIntervalSince(start))
        else { continue }
        return Coordinate(
          latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
      }
    } catch {}
    return nil
  }
}
