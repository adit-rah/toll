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
  public init?(
    _ saved: Saved, kept: URL, files: any Filing, format: Format<Value> = Format<Value>()
  ) {
    guard saved.place == .kept, let store = files.open(saved, in: kept, format: format)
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
  ///
  /// Over a file that can't be opened yet, only what `value` says that an empty one doesn't is kept, and
  /// it goes on top of what's there later. `read` gives all of it then.
  @discardableResult
  public func keep(_ value: Value) -> Bool { store.keep(value) }

  /// It's there, and can't be opened yet. An answer that's broken or newer isn't meant.
  public var isUnseen: Bool { store.isUnseen }

  /// Nothing is left of it, not in a copy set aside either.
  @discardableResult
  public func drop() -> Bool { store.delete() }

  /// For taking something away: nothing kept before is left, not in a copy set aside either. False when
  /// that has to be asked again, as with a file that can't be opened yet: the rest of it is there still.
  public func keepOnly(_ value: Value) -> Bool {
    !store.isUnseen && store.delete() && (store.write(value) == .saved || store.triesAgain)
  }
}
