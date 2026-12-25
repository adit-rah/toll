import Foundation
import Promises

/// The file all nights are in. Only the app opens it.
public struct NightsFile: Sendable {
  static let format = Format(new: AllNights(), sense: { $0.leaveOutTheImpossible() })
  private let store: SavedStore<AllNights>

  public init?(kept: URL, disk: any Disk = PhoneDisk()) {
    guard let store = SavedStore(.nights, in: kept, format: Self.format, disk: disk) else {
      return nil
    }
    self.store = store
  }

  /// Each time the app opens, with the real lock's nights. Never with a stand-in's. `earlier` is asked
  /// for the earlier app's until they've come over, and answers nil when they can't be read yet. False
  /// when it couldn't be saved: the next time the app opens is soon enough.
  @discardableResult
  public func fill(
    from lock: [NightRecord], earlier: () -> [NightRecord]?, at now: Date, in calendar: Calendar
  ) -> Bool {
    let found = store.read()
    let held = found.value ?? AllNights()
    var new: [NightRecord]? = []
    if !held.hasEarlier { new = earlier() }
    // Decided again inside, on what's really there then.
    func filled(_ held: AllNights) -> AllNights {
      var all = held
      if let new {
        all.add(new, at: now, in: calendar)
        all.hasEarlier = true
      }
      all.add(lock, at: now, in: calendar)
      return all
    }
    if case .value = found, filled(held) == held { return true }
    return store.change { $0 = filled($0 ?? AllNights()) } == .saved
  }

  /// Nil when it can't be read now. That isn't "no nights".
  public func read() -> AllNights? {
    switch store.read() {
    case .value(let all), .part(let all, _): all
    case .nothing: AllNights()
    case .shut, .newer, .unreadable: nil
    }
  }
}
