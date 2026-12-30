import Foundation
import SavedFiles
import Synchronization

/// The app's files, for whoever answers a tap: the change is there for everyone who reads at once, and
/// goes to the disk behind them. Only for files that keep what couldn't be saved. Any other is given as it
/// is, because there someone is told whether it was.
public struct BehindFiles: Filing {
  private let files: KeptFiles
  private let shelf: Shelf

  /// `door` is the one of the parts that are in now.
  public init(_ files: KeptFiles, _ behind: Behind, door: @escaping @Sendable () -> Door) {
    self.files = files
    shelf = Shelf(behind, door)
  }

  public var disk: any Disk { files.disk }

  public func open<Value: Codable & Sendable & Equatable>(
    _ saved: Saved, in folder: URL, format: Format<Value>
  ) -> (any Storing<Value>)? {
    guard let file = files.open(saved, in: folder, format: format), file.triesAgain else {
      return files.open(saved, in: folder, format: format)
    }
    return shelf.file(saved, in: folder, over: file) ?? file
  }

  /// The lane of the answers in setup and the plan.
  public static let answers = "answers"

  /// For one that another part opened its own way.
  public func behind<Value: Codable & Sendable & Equatable>(
    _ saved: Saved, in folder: URL, _ file: any Storing<Value>
  ) -> any Storing<Value> { shelf.file(saved, in: folder, over: file) ?? file }

  /// Does something to a file once what it holds now is on the disk.
  public func afterSaving(_ saved: Saved, in folder: URL, _ work: @escaping @Sendable () -> Void) {
    shelf.afterSaving(saved, in: folder, work)
  }

  /// Whatever couldn't be taken away. It may take as long as the disk does.
  public func tryAgain() { shelf.tryAgain() }

  /// Every file that a part has opened, read once through. After that a page has them without the disk. It
  /// takes as long as the disk does.
  public func readAhead() { shelf.readAhead() }

  /// One of each, however often it's opened, or two would each think they know what's in it.
  private final class Shelf: Sendable {
    private let behind: Behind
    private let door: @Sendable () -> Door
    private let open = Mutex<[String: any Owing]>([:])

    init(_ behind: Behind, _ door: @escaping @Sendable () -> Door) {
      (self.behind, self.door) = (behind, door)
    }

    func file<Value: Codable & Sendable & Equatable>(
      _ saved: Saved, in folder: URL, over file: any Storing<Value>
    ) -> BehindFile<Value>? {
      let id = folder.appendingPathComponent(saved.id).path
      return open.withLock { open in
        if let one = open[id] { return one as? BehindFile<Value> }
        let new = BehindFile(
          file, id: id, lane: Self.together.contains(saved.id) ? BehindFiles.answers : id, behind,
          door)
        open[id] = new
        return new
      }
    }

    func afterSaving(_ saved: Saved, in folder: URL, _ work: @escaping @Sendable () -> Void) {
      let id = folder.appendingPathComponent(saved.id).path
      guard let file = open.withLock({ $0[id] }) else { return work() }
      file.afterSaving(work)
    }

    func tryAgain() { for file in open.withLock({ Array($0.values) }) { file.tryAgain() } }

    func readAhead() { for file in open.withLock({ Array($0.values) }) { file.readAhead() } }

    /// These say things about each other, so none is on the disk before what was said earlier.
    private static let together = Set([Saved.setup, .plan].map(\.id))
  }
}

protocol Owing: Sendable {
  func readAhead()
  func tryAgain()
  func afterSaving(_ work: @escaping @Sendable () -> Void)
}

/// One file whose changes are answered from memory. What nobody has seen whole, because it's shut, broken
/// or newer, isn't changed here: that goes straight to the file under it, which knows what may be done.
final class BehindFile<Value: Codable & Sendable & Equatable>: Storing, Owing {
  typealias Reading = SavedStore<Value>.Reading
  private enum Owed {
    case value(Value)
    case nothing
    /// With nothing left of what was there before.
    case onlyValue(Value)
  }
  private struct State {
    var door: ObjectIdentifier?
    /// The file as everyone who reads gets it. Nil until it has been seen whole.
    var known: Value??
    var owed: Owed?
    /// What's to be done once that is on the disk.
    var then: (@Sendable () -> Void)?
  }

  private let file: any Storing<Value>
  private let id: String
  private let lane: String
  private let behind: Behind
  private let door: @Sendable () -> Door
  private let state = Mutex(State())
  let triesAgain = true

  init(
    _ file: any Storing<Value>, id: String, lane: String, _ behind: Behind,
    _ door: @escaping @Sendable () -> Door
  ) {
    (self.file, self.id, self.lane) = (file, id, lane)
    (self.behind, self.door) = (behind, door)
  }

  /// Nil once everything is being deleted. What was held before that is gone.
  private func use<T: Sendable>(or shut: T, _ body: (inout State) -> T) -> T {
    let door = door()
    guard door.isOpen else { return shut }
    return state.withLock { state in
      if state.door != ObjectIdentifier(door) { state = State(door: ObjectIdentifier(door)) }
      return body(&state)
    }
  }

  private func look(_ state: inout State) -> Reading {
    if let known = state.known { return known.map { .value($0) } ?? .nothing }
    let found = file.read()
    switch found {
    case .value(let value): state.known = .some(value)
    case .nothing: state.known = .some(nil)
    case .part, .shut, .newer, .unreadable: break
    }
    return found
  }

  /// False when nobody has seen the file whole.
  private func hold(_ value: Value?, _ owed: Owed, in state: inout State) -> Bool {
    _ = look(&state)
    guard state.known != nil else { return false }
    state.known = .some(value)
    state.owed = owed
    behind.ask(id, in: lane) { [self] in save() }
    return true
  }

  private func save() {
    let (owed, then) = use(or: (nil, nil)) { state in
      defer { (state.owed, state.then) = (nil, nil) }
      return (state.owed, state.then)
    }
    defer { then?() }
    switch owed {
    case nil: break
    case .value(let value): save(value)
    case .nothing: if !file.delete() { again(.nothing) }
    case .onlyValue(let value):
      if file.delete() { save(value) } else { again(.onlyValue(value)) }
    }
  }

  private func save(_ value: Value) {
    if file.write(value) != .saved { behind.couldNotSave() }
  }

  /// It couldn't be taken away now. The next change does it, or the next return to the front.
  private func again(_ owed: Owed) {
    use(or: ()) { state in if state.owed == nil { state.owed = owed } }
  }

  func afterSaving(_ work: @escaping @Sendable () -> Void) {
    use(or: ()) { $0.then = work }
    behind.ask(id, in: lane) { [self] in save() }
  }

  func tryAgain() {
    let isOwed = use(or: false) { $0.owed != nil }
    if isOwed { behind.ask(id, in: lane) { [self] in save() } }
  }

  func readAhead() { _ = read() }
  func read() -> Reading { use(or: .shut) { look(&$0) } }

  /// What's to be gone first goes first.
  private func put(_ value: Value, in state: inout State) -> Bool {
    switch state.owed {
    case .nothing, .onlyValue: hold(value, .onlyValue(value), in: &state)
    case .value, nil: hold(value, .value(value), in: &state)
    }
  }

  func write(_ value: Value) -> SavedStore<Value>.Wrote {
    use(or: false) { put(value, in: &$0) } ? .saved : file.write(value)
  }

  func keep(_ value: Value) -> Bool {
    let isHeld = use(or: false) { state in
      if case .value(let held) = look(&state), held == value { return true }
      return put(value, in: &state)
    }
    return isHeld || file.keep(value)
  }

  func change(_ body: (inout Value?) -> Void) -> SavedStore<Value>.Wrote {
    let isHeld = use(or: false) { state in
      _ = look(&state)
      guard let known = state.known else { return false }
      var value = known
      body(&value)
      if let value, value != known { return put(value, in: &state) }
      return true
    }
    return isHeld ? .saved : file.change(body)
  }

  func delete() -> Bool {
    use(or: false) { hold(nil, .nothing, in: &$0) } || file.delete()
  }

  var isUnseen: Bool { use(or: true) { $0.known == nil } && file.isUnseen }

  func reshape() -> Went { file.reshape() }
}
