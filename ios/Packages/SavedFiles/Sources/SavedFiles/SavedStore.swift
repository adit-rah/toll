import Foundation

/// One file from the list. It's replaced whole or not at all. A file that can't be read, or not all of
/// it, is kept beside the new one before that takes its place, and so is one in an older shape.
public struct SavedStore<Value: Codable & Sendable>: Sendable {
  public let saved: Saved
  private let folder: URL
  private let format: Format<Value>
  public private(set) var disk: any Disk
  private let name: String
  private let run: Attempt.Run

  public enum Reading: Sendable {
    case nothing
    case value(Value)
    /// What could be read of it, and the fields something is gone from, such as "answers.coffee" or
    /// "records". A field that's named says nothing: "not asked" and "no" may both be wrong.
    case part(Value, lost: Set<String>)
    /// It's there and can't be opened now, or reading it has stopped the app. Ask again later, and write
    /// nothing.
    case shut
    /// A newer version of the app wrote it. Only that version may change it.
    case newer
    case unreadable

    public var value: Value? {
      switch self {
      case .value(let value), .part(let value, _): value
      case .nothing, .shut, .newer, .unreadable: nil
      }
    }
  }

  public enum Wrote: Sendable, Equatable {
    case saved
    /// The phone is locked, or another program holds it. The old file is as it was.
    case notNow
    case newer
    /// Such as a full disk. The old file is as it was.
    case failed
  }

  /// Nil for something that isn't a file with one name.
  public init?(
    _ saved: Saved, in folder: URL, format: Format<Value> = Format(), disk: any Disk = PhoneDisk()
  ) {
    self.init(saved, in: folder, format: format, disk: disk, run: .this)
  }

  init?(
    _ saved: Saved, in folder: URL, format: Format<Value>, disk: any Disk, run: Attempt.Run
  ) {
    guard saved.place.isFile, saved.age == .now, case .exact(let name) = saved.name else {
      return nil
    }
    self.saved = saved
    self.folder = folder
    self.format = format
    self.disk = disk
    self.name = name
    self.run = run
  }

  /// The same file through another disk, for someone who wants to know how each write went.
  public func on(_ disk: any Disk) -> Self {
    var store = self
    store.disk = disk
    return store
  }

  public func read() -> Reading { look().reading }

  @discardableResult
  public func write(_ value: Value) -> Wrote { change { $0 = value } }

  /// Reads, changes and writes while no other program can. `body` gets nil when there's nothing it can
  /// read, and leaving it nil writes nothing.
  @discardableResult
  public func change(_ body: (inout Value?) -> Void) -> Wrote {
    var wrote = Wrote.notNow
    let ran = disk.hold(url) {
      let (found, isWorthKeeping) = look()
      switch found {
      case .shut: return
      case .newer:
        wrote = .newer
        return
      case .nothing, .value, .part, .unreadable: break
      }
      var value = found.value
      body(&value)
      guard let value else {
        wrote = .saved
        return
      }
      wrote = !isWorthKeeping || keepAside() ? replace(with: value) : .failed
    }
    return ran ? wrote : .notNow
  }

  /// Puts `value` in the file's place without opening the file: on a locked phone a new one can be made,
  /// and an old one can't be opened. Only for a file that always holds the newest of something and
  /// nothing else. The old one is there until the new one has been written and read back.
  @discardableResult
  public func overwrite(_ value: Value) -> Wrote {
    var wrote = Wrote.notNow
    let ran = disk.hold(url) { wrote = replace(with: value, readsBack: true) }
    return ran ? wrote : .notNow
  }

  /// The one thing that removes a file nobody can read, or one from a newer version.
  @discardableResult
  public func delete() -> Bool {
    var isGone = false
    let ran = disk.hold(url) {
      let names = (disk.names(in: folder) ?? [name]).filter(saved.covers(fileNamed:))
      isGone = names.allSatisfy { (try? disk.remove(folder.appendingPathComponent($0))) != nil }
    }
    return ran && isGone
  }

  /// The older copies beside it, when what someone wants forgotten may be in them.
  public func deleteCopies() {
    _ = disk.hold(url) {
      for old in disk.names(in: folder) ?? [] where Aside.number(of: old, from: name) != nil {
        try? disk.remove(folder.appendingPathComponent(old))
      }
    }
  }

  /// A value as the file would have it, for keeping it somewhere else meanwhile.
  public func data(of value: Value) throws -> Data { try format.encode(value) }

  /// What such a copy says. Nil when any of it can't be read.
  public func whole(_ data: Data) -> Value? {
    guard case .value(let value, let state) = format.quick(data) ?? format.rest(data),
      state.lost.isEmpty
    else { return nil }
    return value
  }

  /// The same for what's inside, without the version around it.
  func whole(inside data: Data) -> Value? {
    whole(Data(#"{"schema":\#(format.schema),"value":"#.utf8) + data + Data("}".utf8))
  }

  /// The value before anyone has filled it in. Nil for a type that can't be read from nothing.
  var blank: Value? { format.new ?? whole(inside: Data("{}".utf8)) }

  /// Whether a newer version of the app wrote such a copy.
  public func isNewer(_ data: Data) -> Bool {
    if case .newer = format.quick(data) { true } else { false }
  }

  private var url: URL { folder.appendingPathComponent(name) }

  /// What's there, and whether the file has something that writing the value would lose.
  private func look() -> (reading: Reading, isWorthKeeping: Bool) {
    switch disk.look(at: url) {
    case .nothing: (.nothing, false)
    case .shut: (.shut, false)
    case .data(let data):
      switch format.quick(data) ?? rest(data) {
      case .value(let value, let state):
        (
          state.lost.isEmpty ? .value(value) : .part(value, lost: state.lost), state.isWorthKeeping
        )
      case .newer: (.newer, false)
      case .unreadable: (.unreadable, true)
      // It has stopped the app before. Another version may do better, so nothing is written either.
      case nil: (.shut, false)
      }
    }
  }

  /// In an older shape, and nothing in it is broken.
  var isOnlyOlder: Bool {
    guard case .data(let data) = disk.look(at: url), !format.isWhole(data),
      case .value(_, let state) = rest(data)
    else { return false }
    return state.isOlder && state.lost.isEmpty
  }

  private func rest(_ data: Data) -> Format<Value>.Read? {
    let mark = folder.appendingPathComponent(Aside.trying(name))
    let attempt = Attempt(run: run, mark: mark, opens: saved.opens, disk: disk)
    guard attempt.begin() else { return nil }
    defer { attempt.end() }
    return format.rest(data)
  }

  private func replace(with value: Value, readsBack: Bool = false) -> Wrote {
    let new = folder.appendingPathComponent(Aside.new(name))
    do {
      let data = try format.encode(value)
      try disk.put(data, at: new, opens: saved.opens, inBackup: saved.isInBackup)
      // A locked phone can't open it again. There, `put` having ended well is all there is.
      if readsBack, ![.data(data), .shut].contains(disk.look(at: new)) {
        throw CocoaError(.fileWriteUnknown)
      }
      try disk.move(new, over: url)
      return .saved
    } catch {
      try? disk.remove(new)
      return .failed
    }
  }

  /// The first one and the newest two stay: the first is what was lost, and the newest is what's being
  /// lost now.
  private func keepAside() -> Bool {
    guard let names = disk.names(in: folder) else { return false }
    let kept = names.compactMap { Aside.number(of: $0, from: name) }.sorted()
    func aside(_ number: Int) -> URL { folder.appendingPathComponent(Aside.name(name, number)) }
    // It may have been kept already, by a try that got no further.
    if let last = kept.last, case .data(let data) = disk.look(at: aside(last)),
      disk.look(at: url) == .data(data)
    {
      return true
    }
    let next = (kept.last ?? 0) + 1
    guard (try? disk.copy(url, to: aside(next))) != nil else { return false }
    for old in kept.dropFirst().dropLast(1) { try? disk.remove(aside(old)) }
    return true
  }
}
