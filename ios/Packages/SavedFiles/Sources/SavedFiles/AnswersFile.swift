import Foundation

/// What was found of what someone answered.
public enum Answers<Value: Sendable & Equatable>: Sendable, Equatable {
  /// Nothing was ever written.
  case none
  case kept(Value)
  /// There's a file, and it can't be read now: the phone is locked, an answer in it is broken or a newer
  /// version wrote it. That's never "not asked" and never "no".
  case unread

  public var value: Value? { if case .kept(let value) = self { value } else { nil } }
}

/// What the pages of one part keep for themselves, in a file of its own. `Value` is that part's.
public struct AnswersFile<Value: Codable & Sendable & Equatable>: Sendable {
  let store: any Storing<Value>

  /// `saved` is a row in the kept folder, such as `.setup`.
  public init?(_ saved: Saved, kept: URL, files: any Filing) {
    guard saved.place == .kept, let store = files.open(saved, in: kept, format: Format<Value>())
    else { return nil }
    self.store = store
  }

  public init?(_ saved: Saved, kept: URL, disk: any Disk = PhoneDisk()) {
    self.init(saved, kept: kept, files: PlainFiles(disk))
  }

  /// Again each time the app opens, for as long as it's `unread`.
  public func read() -> Answers<Value> {
    switch store.read() {
    case .nothing: .none
    case .value(let value): .kept(value)
    // An answer that's gone would read as one that was never given.
    case .part, .shut, .newer, .unreadable: .unread
    }
  }

  /// After every answer. What couldn't be read is kept beside it. False when it couldn't be saved: go on
  /// with the answer. The same one again while it waits is true.
  @discardableResult
  public func keep(_ value: Value) -> Bool {
    if case .value(let held) = store.read(), held == value { return true }
    return store.write(value) == .saved
  }

  /// Nothing is left of it, not in a copy set aside either.
  @discardableResult
  public func drop() -> Bool { store.delete() }

  /// For taking something away: nothing kept before is left, not in a copy set aside either. False when
  /// that has to be asked again.
  public func keepOnly(_ value: Value) -> Bool {
    store.delete() && (store.write(value) == .saved || store.triesAgain)
  }
}
