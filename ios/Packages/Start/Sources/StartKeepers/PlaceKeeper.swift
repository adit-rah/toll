import Foundation
import Promises
import Start

/// "Only at home", and the sky where they are. It saves nothing of its own: home is the lock's.
public final class PlaceKeeper: HostedPart, WatchingPart {
  public var changed: () -> Void = {}
  public var planShouldHear: () -> Void = {}
  private let sense: any PlaceSensing
  private let clock: () -> Date
  private let keepSky: @MainActor (SkyPlace, Date) async -> Bool
  private var lock: (any LockPart)?
  private var access = PlaceAccess.notAsked
  private var told: PlaceRules.Told?
  private var toldAt: Date?
  private var work: Task<Void, Never>?

  public init(
    _ sense: any PlaceSensing, clock: @escaping () -> Date,
    keepSky: @escaping @MainActor (SkyPlace, Date) async -> Bool
  ) {
    self.sense = sense
    self.clock = clock
    self.keepSky = keepSky
  }

  public func fill(_ snapshot: inout Snapshot) {
    snapshot.own[.placeAccess] = access
    // Home is watched only while "Only at home" is on, so only then can a daytime lock be held to it.
    if let lock, lock.rules().onlyAtHome, let home = lock.places().first(where: \.isHome) {
      snapshot.places = [PlaceNow(id: home.id, name: home.name, allowed: access == .always)]
    }
    // Until iPhone has been asked there's nothing to open its settings for, also after "only once".
    snapshot.allowed[.location] = access == .notAsked ? nil : access == .always
  }

  public func look(_ started: Started, _ snapshot: Snapshot) {
    lock = started.lock
    zone = snapshot.calendar.timeZone
    settle()
  }

  /// One at a time, in the order they were asked for.
  private func settle() {
    let before = work
    work = Task { [weak self] in
      await before?.value
      await self?.tellLock()
    }
  }

  private func tellLock() async {
    let now = await sense.access()
    if now != access {
      access = now
      changed()
    }
    guard let lock else { return }
    let rules = lock.rules()
    let home = lock.places().first(where: \.isHome)
    let isWatched = rules.onlyAtHome && now == .always
    // Watched first: after a move, what iPhone says must be about the new circle.
    let watch = PlaceRules.tell(now, onlyAtHome: rules.onlyAtHome, home: home, inside: nil).watch
    if told == nil || watch != told?.watch { await sense.watch(watch) }
    let next = PlaceRules.tell(
      now, onlyAtHome: rules.onlyAtHome, home: home,
      inside: isWatched ? await sense.isInside() : nil)
    // The lock believes an answer for a day, so it hears the same one again before that.
    let at = clock()
    let isFresh = toldAt.map { abs(at.timeIntervalSince($0)) < Self.sayAgain } ?? false
    guard next != told || !isFresh else { return }
    (told, toldAt) = (next, at)
    if !next.seen.isEmpty { await lock.seen(next.seen, at: at) }
  }

  public func ask(_ question: SystemQuestion) async -> Bool? {
    guard question == .location else { return nil }
    access = await sense.ask(always: true)
    return access != .refused && access != .notAsked
  }

  /// Nil for what isn't this part's, and for what couldn't be done, so the page is told.
  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    guard case .own(let asked) = command,
      let order = asked.read(as: PlaceOrder.self, for: PlaceOrder.part)
    else { return nil }
    // In turn: a second tap, or "Turn off", waits for a home that's still being read.
    let before = work
    let doing = Task { [weak self] in
      await before?.value
      return await self?.follow(order, at: now) ?? false
    }
    work = Task { _ = await doing.value }
    settle()
    await work?.value
    return await doing.value ? .done : nil
  }

  private func follow(_ order: PlaceOrder, at now: Date) async -> Bool {
    switch order {
    case .setHome(let name): await setHome(name, at: now)
    case .onlyAtHomeOff: await turnOff(at: now)
    case .skyHere: await skyHere(at: now)
    }
  }

  private func setHome(_ name: String, at now: Date) async -> Bool {
    guard let lock, let here = await sense.here(roughly: false) else { return false }
    let id = lock.places().first(where: \.isHome)?.id ?? sense.newID()
    let home = SavedPlace(
      id: id, name: name, latitude: here.latitude, longitude: here.longitude,
      meters: Self.homeMeters, isHome: true)
    guard await took(lock.send(.savePlace(home), at: now)) else { return false }
    var rules = lock.rules()
    rules.onlyAtHome = true
    guard await took(lock.send(.setRules(rules), at: now)) else { return false }
    // They're standing in it.
    await lock.seen([id: true], at: now)
    told = nil
    return true
  }

  private func turnOff(at now: Date) async -> Bool {
    guard let lock else { return false }
    var rules = lock.rules()
    rules.onlyAtHome = false
    guard await took(lock.send(.setRules(rules), at: now)) else { return false }
    if let home = lock.places().first(where: \.isHome) {
      return await took(lock.send(.deletePlace(home.id), at: now))
    }
    return true
  }

  private func took(_ answer: LockAnswer) -> Bool {
    if case .refused = answer { false } else { true }
  }

  private var zone = TimeZone.gmt

  private func skyHere(at now: Date) async -> Bool {
    var can = await sense.access()
    if can == .notAsked { can = await sense.ask(always: false) }
    access = can
    guard can == .always || can == .whileOpen, let here = await sense.here(roughly: true),
      let sky = SkyPlace.nearest(latitude: here.latitude, longitude: here.longitude, zone: zone)
    else { return false }
    return await keepSky(sky, now)
  }

  /// Deleting everything takes the watched place by the list.
  public func forget() async {
    // What's under way ends first, so that it can't watch home again afterwards.
    await work?.value
    (told, toldAt, lock) = (nil, nil, nil)
  }
  public func settled() async { await work?.value }

  private static let homeMeters = 150.0
  private static let sayAgain: TimeInterval = 3600
}
