import Foundation
import Promises

/// Where the plan's one file is kept. Reading and writing it is an adapter's job.
public protocol PlanStore: Sendable {
  func read() -> PlanStored
  func write(_ data: Data)
  /// Only for someone who asks to start over or forget everything.
  func delete()
}

public enum PlanStored: Sendable, Equatable {
  case nothing
  case data(Data)
  /// There's a file, and it can't be read just now.
  case unreadable
}

/// The state as it was found. A file that's there and can't be read is never written over.
struct Loaded {
  var state = State()
  var writable = true
  /// False while there's a file that hasn't given up what it holds.
  var readable = true
  /// Written by a newer version of the app, which only that version may change.
  var newer = false
  var undo: Undo?
  /// The checked nights, kept until the stored ones change.
  var checked: (days: [SleepDay], nights: [CleanNight])?

  mutating func nights(of days: [SleepDay]) -> [CleanNight] {
    if let checked, checked.days == days { return checked.nights }
    let nights = Days.read(days)
    checked = (days, nights)
    return nights
  }

  static func from(_ stored: PlanStored) -> Loaded {
    var loaded = Loaded()
    switch stored {
    case .nothing: break
    case .unreadable:
      loaded.writable = false
      loaded.readable = false
    case .data(let data):
      struct Version: Decodable { var schema: Int? }
      if let version = try? JSONDecoder().decode(Version.self, from: data),
        (version.schema ?? State.current) > State.current
      {
        loaded.newer = true
      }
      if let state = try? JSONDecoder().decode(State.self, from: data) {
        loaded.state = state
        loaded.writable = !loaded.newer
      } else {
        loaded.writable = false
        loaded.readable = false
      }
    }
    return loaded
  }
}

extension State {
  var encoded: Data? {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return try? encoder.encode(self)
  }
}

extension Planner {
  public static let fileName = "plan.json"

  /// For the list of every file the app writes. It holds answers about health, so it's never in a
  /// backup.
  public static let savedFile = SavedFile(
    fileName, holds: "Your plan, your answers and the sleep times it was made from",
    writer: .plan, kept: .untilDeleted, aboutHealth: true)
}
