import Foundation
import SavedFiles

/// How every part gets to its files in the app. "Delete everything" lets the parts of a start go and
/// begins new ones, and some who keep a file live on: they get whichever `Waiting` is there each time.
public struct KeptFiles: Filing {
  private let waiting: @Sendable () -> Waiting
  private let bare: any Disk

  public init(disk: any Disk = PhoneDisk(), _ waiting: @escaping @Sendable () -> Waiting) {
    self.waiting = waiting
    bare = disk
  }

  public var disk: any Disk { DoorDisk(bare) { [waiting] in waiting().door } }

  public func open<Value: Codable & Sendable & Equatable>(
    _ saved: Saved, in folder: URL, format: Format<Value>
  ) -> (any Storing<Value>)? {
    guard let file = SavedStore(saved, in: folder, format: format, disk: bare) else { return nil }
    guard let row = saved.waiting else { return DooredFile(file: file, waiting: waiting) }
    guard let beside = SavedStore<WaitingSave>(row, in: folder, disk: bare) else { return nil }
    return WaitingFile(file: file, beside: beside, waiting: waiting)
  }

  /// For a file that something else writes too, or a part that ends with its start. Nil once it's shut.
  public func open<Value: Codable & Sendable & Equatable>(
    _ saved: Saved, in folder: URL, format: Format<Value>, join: Join<Value>
  ) -> KeptStore<Value>? {
    guard let file = SavedStore(saved, in: folder, format: format, disk: bare),
      let row = saved.waiting, let beside = SavedStore<WaitingSave>(row, in: folder, disk: bare)
    else { return nil }
    return waiting().keep(file, beside: beside, join: join)
  }
}

/// One whose failed saves wait. Shut, it reads as a file that can't be opened now.
private struct WaitingFile<Value: Codable & Sendable & Equatable>: Storing {
  let file: SavedStore<Value>
  let beside: SavedStore<WaitingSave>
  let waiting: @Sendable () -> Waiting
  let triesAgain = true

  private var now: KeptStore<Value>? { waiting().keep(file, beside: beside, join: .whole()) }

  func read() -> SavedStore<Value>.Reading { now?.read() ?? .shut }
  func write(_ value: Value) -> SavedStore<Value>.Wrote { now?.write(value) ?? .notNow }
  func change(_ body: (inout Value?) -> Void) -> SavedStore<Value>.Wrote {
    now?.change(body) ?? .notNow
  }
  func keep(_ value: Value) -> Bool { now?.keep(value) ?? false }
  var isUnseen: Bool { now?.isUnseen ?? true }
  func delete() -> Bool { now?.delete() ?? false }
  func reshape() -> Went { now?.reshape() ?? .notNow }
}

/// One whose row says why its failed saves needn't wait.
private struct DooredFile<Value: Codable & Sendable & Equatable>: Storing {
  let file: SavedStore<Value>
  let waiting: @Sendable () -> Waiting
  let triesAgain = false
  var isUnseen: Bool { now?.isUnseen ?? true }

  /// The door it had as it set out: a step of it may be over only after the next one is open.
  private var now: SavedStore<Value>? {
    let door = waiting().door
    return door.isOpen ? file.on(DoorDisk(file.disk, door: door)) : nil
  }

  func read() -> SavedStore<Value>.Reading { now?.read() ?? .shut }
  func write(_ value: Value) -> SavedStore<Value>.Wrote { now?.write(value) ?? .notNow }
  func change(_ body: (inout Value?) -> Void) -> SavedStore<Value>.Wrote {
    now?.change(body) ?? .notNow
  }
  func delete() -> Bool { now?.delete() ?? false }
  func reshape() -> Went { now?.reshape() ?? .notNow }
}
