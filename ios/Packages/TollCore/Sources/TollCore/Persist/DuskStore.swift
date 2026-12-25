import Foundation

/// The shared state file (D11): one coordinated JSON file in the App Group, read and written by the
/// app and the extensions. It never loses a person (#140): older files are migrated on read, values
/// it can't read fall back or drop alone, a file it can't read at all is kept aside rather than
/// written over, and a newer build's file it mustn't write (`minReader`) is only read.
public struct DuskStore: StatePort {
  public let url: URL
  /// Where the night comes back from when the file has lost it (`Recovery`).
  let nights: NightLog
  /// Written into the file as `writtenBy`.
  let build: String?
  /// A coordinated read; tests stand in for a process whose coordination is refused.
  var coordinatedRead: @Sendable (URL) -> FileContents = { CoordinatedFile.contents($0) }

  public init(url: URL = AppGroup.file("state.json"), nights: NightLog = NightLog()) {
    self.url = url
    self.nights = nights
    let info = Bundle.main.infoDictionary
    build = (info?["CFBundleShortVersionString"] as? String).map { version in
      (info?["CFBundleVersion"] as? String).map { "\(version) (\($0))" } ?? version
    }
  }

  /// Never writes.
  public func load() -> DuskState {
    loadIfReadable() ?? DuskState()
  }

  /// Nil when the file is there but can't be opened (`StateFile.loadIfReadable`).
  public func loadIfReadable() -> DuskState? { file.loadIfReadable() }

  public func update<T>(_ body: (inout DuskState, StateAccess) -> T) -> Stored<T>? {
    update(body, written: { _, _ in })
  }

  public func update<T>(
    _ body: (inout DuskState, StateAccess) -> T, written: (T, StateAccess) -> Void
  ) -> Stored<T>? {
    file.update(now: { Date() }, body, written: written)
  }

  private var file: StateFile<DuskState> {
    var file = StateFile<DuskState>(
      url: url, read: { read($0, now: Date()) },
      encode: { state in
        state.schema = DuskState.schema
        state.minReader = state.reader
        state.writtenBy = build
        return try? Self.encoder.encode(state)
      })
    file.coordinatedRead = coordinatedRead
    return file
  }

  typealias Reading = StateFile<DuskState>.Reading

  func read(_ data: Data, now: Date) -> Reading {
    var reading = Self.reading(data)
    // Lost: the file couldn't be read, or it was set up and its night couldn't be.
    let lost = reading.schema == nil || reading.state.setupFinishedAt != nil
    if lost, reading.state.sleepBlock == nil {
      Recovery.restoreNight(&reading.state, from: nights.latestRecord(), now: now)
    }
    return reading
  }

  /// The state a file holds, migrated: what every reader works from.
  static func decode(_ data: Data) -> DuskState { reading(data).state }

  private static var unreadable: Reading {
    Reading(state: DuskState(), schema: nil, current: DuskState.schema)
  }

  /// Migrates, then decodes lossily; nothing here writes.
  static func reading(_ data: Data) -> Reading {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return unreadable
    }
    if object["schema"] == nil, object["settings"] != nil {
      guard let legacy = try? decoder.decode(LegacyStateV1.self, from: data) else {
        return unreadable
      }
      return Reading(state: Migration.fromV1(legacy), schema: 1, current: DuskState.schema)
    }
    let labelled = object["schema"] as? Int ?? 2
    // Every build that writes `minReader` writes it. Without it, the file was written by a build
    // from before #140, which kept whatever `schema` it read: a newer number over its own shape,
    // after a downgrade. So it's that build's shape, schema 2, whatever the label says.
    let schema = object["minReader"] == nil ? min(labelled, 2) : labelled
    let minReader = object["minReader"] as? Int ?? schema
    var source = data
    if schema < DuskState.schema {
      let upgraded = Migration.upgrade(object, from: schema)
      guard let json = try? JSONSerialization.data(withJSONObject: upgraded) else {
        return unreadable
      }
      source = json
    }
    guard
      let (state, lost) = try? DecodeReport.collect({
        try decoder.decode(DuskState.self, from: source)
      })
    else { return unreadable }
    var current = state
    current.schema = DuskState.schema
    current.minReader = current.reader
    return Reading(
      state: current, schema: schema, current: DuskState.schema,
      writable: minReader <= DuskState.schema, lost: lost)
  }

  static var encoder: JSONEncoder { LockJSON.encoder }
  static var decoder: JSONDecoder { LockJSON.decoder }
}
