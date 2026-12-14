@preconcurrency import CoreLocation
import OSLog
import TollCore

/// The region adapter (docs/architecture.md): one CLMonitor condition per place, keyed by the place's
/// id. Region events relaunch the app when it is closed, as long as it holds Always, so `watch` runs at
/// every launch before anything else waits (decisions D10).
public actor PlaceMonitor {
  public static let shared = PlaceMonitor()

  static let monitorName = "places"

  private var opening: Task<CLMonitor, Never>?
  /// From iOS 18, Always only takes effect while a session asking for it is held.
  private var session: CLServiceSession?
  private let logger = Logger(subsystem: "com.advan.toll", category: "places")
  /// A renewal is under way: what iOS kept is stale until every place is added again.
  private var renewing = false
  /// Renewals finished so far, so a reading can be dated against them (D153).
  private var renewals = 0

  /// What the system last decided for each watched place, and whether it can be trusted: read
  /// with no renewal under way from start to end, at `generation` renewals.
  public struct Reading: Sendable {
    public var records: [PlaceID: Presence]
    public var generation: Int
    public var fresh: Bool
  }

  /// Only one monitor per name may be open in a process; every caller shares this one.
  private func monitor() async -> CLMonitor {
    if let opening { return await opening.value }
    let task = Task { await CLMonitor(Self.monitorName) }
    opening = task
    return await task.value
  }

  /// Delivers each change of presence for as long as the app runs.
  public func watch(_ onChange: @escaping @Sendable (PlaceID, Presence) async -> Void) async {
    if session == nil { session = CLServiceSession(authorization: .always) }
    let monitor = await monitor()
    do {
      for try await event in await monitor.events {
        guard let presence = Self.presence(event) else { continue }
        logger.info("place event inside=\(presence.isInside)")
        await onChange(PlaceID(event.identifier), presence)
      }
    } catch {
      logger.error("place events ended: \(error.localizedDescription, privacy: .public)")
    }
  }

  /// What the system last decided for each watched place, for a launch that missed the event.
  /// The actor's awaits let a renewal start or finish mid-read, so a reading says whether one did.
  public func current() async -> Reading {
    let start = renewals
    guard !renewing else { return Reading(records: [:], generation: start, fresh: false) }
    let monitor = await monitor()
    var result: [PlaceID: Presence] = [:]
    for identifier in await monitor.identifiers {
      if let record = await monitor.record(for: identifier),
        let presence = Self.presence(record.lastEvent)
      {
        result[PlaceID(identifier)] = presence
      }
    }
    return Reading(records: result, generation: start, fresh: !renewing && renewals == start)
  }

  /// Watches exactly these places: adds new ones, replaces moved ones, drops the rest. An empty list
  /// (location not in use, D37) stops watching.
  public func sync(_ places: [Place]) async {
    let monitor = await monitor()
    let wanted = Dictionary(uniqueKeysWithValues: places.map { ($0.id.raw, $0) })
    for identifier in await monitor.identifiers where wanted[identifier] == nil {
      await monitor.remove(identifier)
    }
    for (identifier, place) in wanted {
      let record = await monitor.record(for: identifier)
      let circle = record?.condition as? CLMonitor.CircularGeographicCondition
      if let circle, circle.center.latitude == place.latitude,
        circle.center.longitude == place.longitude, circle.radius == place.radiusMeters
      {
        continue
      }
      if record != nil { await monitor.remove(identifier) }
      let center = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
      await monitor.add(
        CLMonitor.CircularGeographicCondition(center: center, radius: place.radiusMeters),
        identifier: identifier)
    }
  }

  /// Always given after being short of it (D153): every condition iOS kept while nothing watched
  /// is removed and the places are added again, so iOS answers for each afresh, with nothing kept
  /// from before. Reads see nothing until it's done.
  /// Returns the renewals finished, this one included.
  @discardableResult
  public func renew(_ places: [Place]) async -> Int {
    renewing = true
    defer {
      renewing = false
      renewals += 1
    }
    let monitor = await monitor()
    for identifier in await monitor.identifiers { await monitor.remove(identifier) }
    await sync(places)
    return renewals + 1
  }

  private static func presence(_ event: CLMonitor.Event) -> Presence? {
    switch event.state {
    case .satisfied: Presence(isInside: true, at: event.date)
    case .unsatisfied: Presence(isInside: false, at: event.date)
    default: nil
    }
  }
}
