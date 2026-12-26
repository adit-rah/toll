import Foundation

/// One saved file, as the part it belongs to sees it.
public protocol Storing<Value>: Sendable {
  associatedtype Value: Codable & Sendable & Equatable

  func read() -> SavedStore<Value>.Reading
  /// Never over something that whoever writes couldn't see: that stays, with what they changed on top,
  /// or nothing is written.
  @discardableResult func write(_ value: Value) -> SavedStore<Value>.Wrote
  /// `write`, unless it's there or waits already. False when it isn't on the disk yet.
  func keep(_ value: Value) -> Bool
  /// In one go. `body` gets nil when there's nothing it can read, and leaving it nil writes nothing.
  @discardableResult func change(_ body: (inout Value?) -> Void) -> SavedStore<Value>.Wrote
  @discardableResult func delete() -> Bool
  func reshape() -> Went
  /// There's a file, it can't be opened now, and whoever asks hasn't seen it.
  var isUnseen: Bool { get }
  /// Whether what couldn't be written is kept, and tried again without being asked.
  var triesAgain: Bool { get }
}

extension SavedStore: Storing where Value: Equatable {
  public var triesAgain: Bool { false }
  public var isUnseen: Bool { if case .shut = read() { true } else { false } }
}

extension Storing {
  public func keep(_ value: Value) -> Bool {
    if case .value(let held) = read(), held == value { return true }
    return write(value) == .saved
  }
}

/// How the parts of the app get to their files. There's one for the whole app: "Delete everything"
/// shuts it, and a save that fails waits in it. A part takes it where it's made, and never opens a file
/// by itself.
public protocol Filing: Sendable {
  /// For work on whatever files there are, such as a job.
  var disk: any Disk { get }
  /// Nil for something that isn't a file with one name.
  func open<Value: Codable & Sendable & Equatable>(
    _ saved: Saved, in folder: URL, format: Format<Value>
  ) -> (any Storing<Value>)?
}

/// Straight to a disk, for a part that's tried by itself. The app never uses it.
public struct PlainFiles: Filing {
  public let disk: any Disk
  public init(_ disk: any Disk = PhoneDisk()) { self.disk = disk }

  public func open<Value: Codable & Sendable & Equatable>(
    _ saved: Saved, in folder: URL, format: Format<Value>
  ) -> (any Storing<Value>)? {
    SavedStore(saved, in: folder, format: format, disk: disk)
  }
}
