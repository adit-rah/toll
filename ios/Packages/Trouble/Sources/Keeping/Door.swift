import Foundation
import SavedFiles
import Synchronization

/// Open until "Delete everything". From then on nothing that was on its way to the disk gets there,
/// however long ago it set out.
public final class Door: Sendable {
  struct Shut: Error {}
  private let open = Mutex(true)

  public init() {}

  public var isOpen: Bool { open.withLock { $0 } }

  /// Waits for no more than one step that puts a file in its place.
  public func shut() { open.withLock { $0 = false } }

  /// A step that's either over before the door shuts or never begins.
  public func pass<T>(_ step: () throws -> T) throws -> T {
    try open.withLock { open in
      guard open else { throw Shut() }
      return try step()
    }
  }
}

/// A disk that takes nothing once its door is shut. Looking and removing go on.
public struct DoorDisk: Disk {
  private let disk: any Disk
  private let now: @Sendable () -> Door

  public init(_ disk: any Disk, door: Door) { self.init(disk) { door } }
  /// Whichever door there is as each step sets out.
  public init(_ disk: any Disk, now: @escaping @Sendable () -> Door) {
    (self.disk, self.now) = (disk, now)
  }

  /// Writing can be stuck for a long time, so the door doesn't wait for it. What it wrote goes if the door
  /// shut meanwhile: `put` gave it no name that counts yet, and all that `extend` adds to is erased too.
  public func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    let door = now()
    try door.pass {}
    try disk.put(data, at: url, opens: opens, inBackup: inBackup)
    guard !door.isOpen else { return }
    try? disk.remove(url)
    throw Door.Shut()
  }
  public func extend(_ url: URL, by data: Data, opens: Saved.Opens) throws {
    let door = now()
    try door.pass {}
    try disk.extend(url, by: data, opens: opens)
    guard !door.isOpen else { return }
    try? disk.remove(url)
    throw Door.Shut()
  }
  public func move(_ url: URL, over other: URL) throws {
    try now().pass { try disk.move(url, over: other) }
  }
  public func copy(_ url: URL, to other: URL) throws {
    try now().pass { try disk.copy(url, to: other) }
  }
  public func make(folder: URL) throws { try now().pass { try disk.make(folder: folder) } }

  public func look(at url: URL) -> OnDisk { disk.look(at: url) }
  public func changed(_ url: URL) -> Date? { disk.changed(url) }
  public func remove(_ url: URL) throws { try disk.remove(url) }
  public func names(in folder: URL) -> [String]? { disk.names(in: folder) }
  public func keepOutOfBackup(_ url: URL) throws { try disk.keepOutOfBackup(url) }
  public func hold(_ url: URL, _ body: () -> Void) -> Bool { disk.hold(url, body) }
}
