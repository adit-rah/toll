import Foundation

/// The one file the state lives in, shared by the app and its extensions: read, changed and written
/// under file coordination. It never loses a person (#140): a file it can't read in full is kept aside
/// before it's written over, and one a newer build wrote is only read. What the file holds is its
/// owner's: `read` makes a state of the bytes, and `encode` the bytes of a state.
public struct StateFile<State: LockHost>: Sendable {
  public var url: URL
  public var read: @Sendable (Data) -> Reading
  /// Nil when it can't be made: then nothing is written.
  public var encode: @Sendable (inout State) -> Data?
  /// A coordinated read; tests stand in for a process whose coordination is refused.
  public var coordinatedRead: @Sendable (URL) -> FileContents = { CoordinatedFile.contents($0) }

  public init(
    url: URL, read: @escaping @Sendable (Data) -> Reading,
    encode: @escaping @Sendable (inout State) -> Data?
  ) {
    self.url = url
    self.read = read
    self.encode = encode
  }

  /// The file as this build reads it, and whether it may write it back.
  public struct Reading {
    public var state: State
    /// The schema the file was written at; nil when it couldn't be read at all.
    public var schema: Int?
    public var writable: Bool
    /// Values given up while reading it.
    public var lost: Int
    /// The schema this build writes.
    public var current: Int

    public init(state: State, schema: Int?, current: Int, writable: Bool = true, lost: Int = 0) {
      self.state = state
      self.schema = schema
      self.current = current
      self.writable = writable
      self.lost = lost
    }

    /// The copy to keep before the first write over this file, if one is needed.
    public func keep(now: Date) -> String? {
      guard let schema else { return "state.unreadable-\(Kept.stamp(now))" }
      if lost > 0 { return "state.partial-\(Kept.stamp(now))" }
      if schema != current { return "state.v\(schema)" }
      return nil
    }
  }

  /// Never writes: ShieldConfig reads through this alone. Nil when the file is there but can't be
  /// opened, so a reader keeps what it had, and the block screen says only what it knows. A refused
  /// coordination isn't enough to make it unreadable: the block screen's process may be refused
  /// one, and then it showed no block while one was on (#218).
  public func loadIfReadable() -> State? {
    switch CoordinatedFile.snapshot(url, coordinated: coordinatedRead) {
    case .missing: State()
    case .unreadable: nil
    case .data(let data): read(data).state
    }
  }

  /// `StatePort.update`. `now` names a copy kept aside, and is asked for only when there is one.
  public func update<T>(
    now: () -> Date, _ body: (inout State, StateAccess) -> T, written: (T, StateAccess) -> Void
  ) -> Stored<T>? {
    var stored: Stored<T>?
    CoordinatedFile.change(url) { contents, writer in
      var state: State
      var access = StateAccess.saved
      switch contents {
      case .unreadable:
        return
      case .missing:
        state = State()
      case .data(let data):
        let reading = read(data)
        state = reading.state
        if !reading.writable {
          access = .readOnly
        } else if let keep = reading.keep(now: now()), !writer.has(keep) {
          // Nothing is written until the file as it was is safe beside it.
          if writer.keep(data, as: keep) {
            Kept.prune(beside: writer.url)
          } else {
            access = .readOnly
          }
        }
      }
      let value = body(&state, access)
      if access == .saved, encode(&state).map(writer.replace(with:)) != true { access = .readOnly }
      written(value, access)
      stored = Stored(value: value, access: access)
    }
    return stored
  }
}

/// How every file the lock keeps writes its values.
public enum LockJSON {
  public static var encoder: JSONEncoder {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = .sortedKeys
    return encoder
  }

  public static var decoder: JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return decoder
  }
}

/// The copies kept beside the state file: the newest few of each kind, so they never pile up.
enum Kept {
  static let kinds = ["state.unreadable-", "state.partial-"]
  static let keep = 3

  static func stamp(_ date: Date) -> String { String(Int(date.timeIntervalSince1970)) }

  static func prune(beside url: URL) {
    let folder = url.deletingLastPathComponent()
    let manager = FileManager.default
    guard let names = try? manager.contentsOfDirectory(atPath: folder.path) else { return }
    for kind in kinds {
      let mine = names.filter { $0.hasPrefix(kind) }.sorted { stampOf($0) > stampOf($1) }
      for name in mine.dropFirst(keep) {
        try? manager.removeItem(at: folder.appending(path: name))
      }
    }
  }

  private static func stampOf(_ name: String) -> Int {
    Int(name.drop { !$0.isNumber }.prefix { $0.isNumber }) ?? 0
  }
}
