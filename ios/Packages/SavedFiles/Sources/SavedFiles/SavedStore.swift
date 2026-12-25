import Foundation

/// One file from the list. It's replaced whole or not at all, and what can't be read is kept beside it
/// before anything takes its place.
public struct SavedStore<Value: Codable & Sendable>: Sendable {
  public let saved: Saved
  private let folder: URL
  private let format: Format<Value>
  private let disk: any Disk
  private let name: String

  public enum Reading {
    case nothing
    case value(Value)
    /// It's there and can't be opened now. Ask again later, and write nothing.
    case shut
    /// A newer version of the app wrote it. Only that version may change it.
    case newer
    case unreadable

    public var value: Value? { if case .value(let value) = self { value } else { nil } }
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
    guard saved.place.isFile, saved.age == .now, case .exact(let name) = saved.name else {
      return nil
    }
    self.saved = saved
    self.folder = folder
    self.format = format
    self.disk = disk
    self.name = name
  }

  public func read() -> Reading { read(disk.look(at: url)) }

  @discardableResult
  public func write(_ value: Value) -> Wrote { change { $0 = value } }

  /// Reads, changes and writes while no other program can. `body` gets nil when there's nothing it can
  /// read, and leaving it nil writes nothing.
  @discardableResult
  public func change(_ body: (inout Value?) -> Void) -> Wrote {
    var wrote = Wrote.notNow
    let ran = disk.hold(url) {
      let found = read(disk.look(at: url))
      switch found {
      case .shut: return
      case .newer:
        wrote = .newer
        return
      case .unreadable:
        guard keepAside() else {
          wrote = .failed
          return
        }
      case .nothing, .value: break
      }
      var value = found.value
      body(&value)
      wrote = value.map(replace) ?? .saved
    }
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

  private var url: URL { folder.appendingPathComponent(name) }

  private func read(_ found: OnDisk) -> Reading {
    switch found {
    case .nothing: .nothing
    case .shut: .shut
    case .data(let data):
      switch format.decode(data) {
      case .value(let value): .value(value)
      case .newer: .newer
      case .unreadable: .unreadable
      }
    }
  }

  private func replace(with value: Value) -> Wrote {
    let new = folder.appendingPathComponent(Aside.new(name))
    do {
      try disk.put(
        format.encode(value), at: new, opens: saved.opens, inBackup: saved.isInBackup)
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
