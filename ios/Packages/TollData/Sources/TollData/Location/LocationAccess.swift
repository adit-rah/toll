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

  /// When Always was last seen given after being short of it (D153): iOS's answers about places
  /// from before it are stale (`PlaceRefill`). Nil when it was never seen to change.
  public var alwaysSince: Date? {
    get { UserDefaults.standard.object(forKey: "alwaysSince") as? Date }
    set { UserDefaults.standard.set(newValue, forKey: "alwaysSince") }
  }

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
    await here(within: seconds, patience: nil) { _ in radiusMeters / 3 }
  }

  /// Home's fix (D153): accurate enough for its smallest size, loosening to its default after a
  /// wait so a phone indoors isn't stalled (`TollConfig.Home.fixAccuracy`).
  public func here(home: TollConfig.Home, within seconds: Double = 20) async -> Coordinate? {
    await here(within: seconds, patience: home.fixPatienceSeconds) {
      home.fixAccuracy(waited: $0)
    }
  }

  private enum Outcome: Sendable {
    case found(Coordinate)
    case patient
    case over
  }

  /// A still phone may send no more updates, so at `patience` the best fix already seen is taken
  /// if it's good enough by then, without waiting for another (D153).
  private func here(
    within seconds: Double, patience: Double?, accuracy: @escaping @Sendable (Double) -> Double
  ) async -> Coordinate? {
    let best = BestFix()
    return await withTaskGroup(of: Outcome.self) { group in
      group.addTask { await Self.firstFix(into: best, accuracy: accuracy) }
      if let patience {
        group.addTask {
          try? await Task.sleep(for: .seconds(patience))
          return .patient
        }
      }
      group.addTask {
        try? await Task.sleep(for: .seconds(seconds))
        return .over
      }
      while let outcome = await group.next() {
        switch outcome {
        case .found(let fix):
          group.cancelAll()
          return fix
        case .patient:
          if let patience, let fix = await best.within(accuracy(patience)) {
            group.cancelAll()
            return fix
          }
        case .over:
          group.cancelAll()
          return nil
        }
      }
      return nil
    }
  }

  /// The first fix within `accuracy` of the seconds waited so far; every fix is offered to `best`.
  nonisolated private static func firstFix(
    into best: BestFix, accuracy: @Sendable (Double) -> Double
  ) async -> Outcome {
    let start = Date()
    do {
      for try await update in CLLocationUpdate.liveUpdates() {
        guard let location = update.location, location.horizontalAccuracy >= 0 else { continue }
        let fix = Coordinate(
          latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        await best.offer(fix, accuracy: location.horizontalAccuracy)
        if location.horizontalAccuracy <= accuracy(Date().timeIntervalSince(start)) {
          return .found(fix)
        }
      }
    } catch {}
    // Updates ended: the timeout decides.
    try? await Task.sleep(for: .seconds(3600))
    return .over
  }
}

/// The most accurate fix seen so far.
private actor BestFix {
  private var best: (fix: LocationAccess.Coordinate, accuracy: Double)?

  func offer(_ fix: LocationAccess.Coordinate, accuracy: Double) {
    if best.map({ accuracy < $0.accuracy }) ?? true { best = (fix, accuracy) }
  }

  func within(_ accuracy: Double) -> LocationAccess.Coordinate? {
    best.flatMap { $0.accuracy <= accuracy ? $0.fix : nil }
  }
}
