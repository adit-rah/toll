import Foundation
import Promises

/// One thing that's wrong with the app itself now.
public struct Fault: Sendable, Equatable {
  public var what: Snag.What
  /// By its name on the one list.
  public var file: SavedFile.ID?
  /// iPhone's name and number for the error, and none of its words.
  public var error: String?
  public var since: Date
  public var last: Date
  public var times: Int

  public init(
    _ what: Snag.What, file: SavedFile.ID? = nil, error: String? = nil, since: Date, last: Date,
    times: Int = 1
  ) {
    self.what = what
    self.file = file
    self.error = error
    self.since = since
    self.last = last
    self.times = times
  }

  /// The same fault again has the same name.
  var name: String { "\(what) \(file ?? "")" }

  /// One failed save that works a moment later is nobody's business, and neither is one crash.
  func isWorthTelling(at now: Date) -> Bool {
    switch what {
    case .lost: true
    case .notSaved: times > 1 && now.timeIntervalSince(since) >= Self.lasting
    case .crashed: times > 1
    // The bare page has said these.
    case .didntOpen, .cantRead: false
    }
  }

  static let lasting: TimeInterval = 60
}

/// Which faults someone has been told about, and when.
public struct Told: Codable, Sendable, Equatable {
  private var faults: [String: Date] = [:]

  public init() {}

  /// The one card, or nothing. What's gone for good comes before what may still be saved. At night it
  /// waits for the morning: there's nothing anyone has to do about it.
  public func next(of faults: [Fault], at now: Date, in calendar: Calendar, isNight: Bool) -> Fault?
  {
    guard !isNight else { return nil }
    let due = faults.filter { fault in
      fault.isWorthTelling(at: now)
        && self.faults[fault.name].map { calendar.isDate($0, inSameDayAs: now) } != true
    }
    let order: [Snag.What] = [.lost, .notSaved, .crashed]
    return order.lazy.compactMap { what in due.first { $0.what == what } }.first
  }

  /// They've read the card and closed it. Every fault it could have been about counts as told, so that
  /// the next one doesn't come up behind it.
  public mutating func heard(_ faults: [Fault], at now: Date) {
    let old = now.addingTimeInterval(-7 * 86_400)
    self.faults = self.faults.filter { $0.value > old }
    for fault in faults where fault.isWorthTelling(at: now) { self.faults[fault.name] = now }
  }
}
