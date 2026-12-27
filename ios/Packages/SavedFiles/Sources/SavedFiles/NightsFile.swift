import Foundation
import Promises

/// The file all nights are in. Only the app opens it.
public struct NightsFile: Sendable {
  static let format = Format(new: AllNights(), sense: { $0.leaveOutTheImpossible() })
  let store: any Storing<AllNights>

  public init?(kept: URL, files: any Filing) {
    guard let store = files.open(.nights, in: kept, format: Self.format) else { return nil }
    self.store = store
  }

  public init?(kept: URL, disk: any Disk = PhoneDisk()) {
    self.init(kept: kept, files: PlainFiles(disk))
  }

  /// Each time the app opens, with the real lock's nights. Never with a stand-in's. `earlier` is asked
  /// for the earlier app's until they've come over, and answers nil when they can't be read yet. False
  /// when it couldn't be saved: the next time the app opens is soon enough. `then` is given what the
  /// file has now, so nobody reads it a second time for that.
  @discardableResult
  public func fill(
    from lock: [NightRecord], earlier: () -> [NightRecord]?, at now: Date, in calendar: Calendar,
    then: (AllNights) -> Void = { _ in }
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
    if case .value = found, filled(held) == held {
      then(held)
      return true
    }
    var written = held
    let isSaved =
      store.change {
        written = filled($0 ?? AllNights())
        $0 = written
      } == .saved
    if isSaved { then(written) } else if let old = found.value { then(old) }
    return isSaved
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
