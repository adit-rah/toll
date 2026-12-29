import Foundation
import Promises

/// Where the plan's one file is kept. Reading and writing it is an adapter's job.
public protocol PlanStore: Sendable {
  func read() -> PlanStored
  func write(_ data: Data)
  /// False when it couldn't be saved. It's tried again at the next chance.
  func write(_ contents: PlanContents) -> Bool
  /// Only for someone who asks to start over or forget everything.
  func delete()
  /// Whatever older copies there are beside the file. What someone wants forgotten is in those too.
  func deleteCopies()
}

extension PlanStore {
  public func deleteCopies() {}
  public func write(_ contents: PlanContents) -> Bool {
    guard let data = contents.state.encoded else { return false }
    write(data)
    return true
  }
}

/// Everything the file holds, for a store that reads and writes it whole. Only the plan looks inside.
public struct PlanContents: Codable, Sendable, Equatable {
  var state: State

  init(_ state: State) { self.state = state }
  /// Before anyone has said anything.
  public init() { state = State() }
  public init(from decoder: any Decoder) throws { state = try State(from: decoder) }
  public func encode(to encoder: any Encoder) throws { try state.encode(to: encoder) }

  /// Its newest version, which the file says itself.
  public static let schema = State.current
}

public enum PlanStored: Sendable, Equatable {
  case nothing
  case data(Data)
  /// `lost` are the fields something couldn't be read from, such as "answers.coffee".
  case contents(PlanContents, lost: Set<String>)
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
  /// Something that couldn't be saved is still only in here.
  var isUnsaved = false
  var undo: Undo?
  /// Either side of the last command that changed anything, should the lock refuse it after all.
  var last: (before: State, after: State)?
  /// No plan has ever been saved here, or its file is gone.
  var isNew = false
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
    case .nothing: loaded.isNew = true
    case .unreadable:
      loaded.writable = false
      loaded.readable = false
    case .contents(let contents, let lost):
      loaded.state = contents.state
      if !lost.isEmpty { loaded.state.unsure.formUnion(Unsure.names(in: lost)) }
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
