import Foundation
import Promises
import SavedFiles
import Start

/// Keeps what one feature's pages asked to have remembered, in a file of its own. The pages say how a
/// command changes it.
public class SavedKeeper<Value: Codable & Sendable & Equatable>: Keeper {
  public let part: String
  public var changed: () -> Void = {}
  private let change: (inout OwnState, OwnCommand) -> Bool
  private let file: AnswersFile<Value>?
  private var held: Value?
  private var isRead = false
  private let addsToWhatIsHeld: Bool
  /// Answers for a list that couldn't be read yet, and an answer that takes something away.
  private var waiting: [OwnCommand] = []

  init(
    _ part: String, in saved: Saved, _ context: PartContext, addsToWhatIsHeld: Bool = false,
    change: @escaping (inout OwnState, OwnCommand) -> Bool
  ) {
    self.part = part
    self.change = change
    self.addsToWhatIsHeld = addsToWhatIsHeld
    file = context.kept.flatMap { AnswersFile(saved, kept: $0, files: context.files) }
  }

  init(
    _ part: String, in saved: Saved, kept: URL?, files: any Filing,
    change: @escaping (inout OwnState, OwnCommand) -> Bool
  ) {
    self.part = part
    self.change = change
    addsToWhatIsHeld = false
    file = kept.flatMap { AnswersFile(saved, kept: $0, files: files) }
  }

  /// The pages' own key for it has the part's name.
  private var key: OwnKey<Value> { OwnKey(part) }

  public func carryOut(_ command: OwnCommand) {
    read()
    // One entry written over a list that can't be read would be all that's left of the list. One that
    // can't be opened yet gets it later, on top of its own.
    if addsToWhatIsHeld, !isRead, let file {
      waiting.append(command)
      if file.isUnseen, let new = changed(held, by: waiting) ?? nil { file.keep(new) }
      return
    }
    guard let new = changed(held, by: [command]) else { return }
    // Nor is one that can't be read taken away unseen.
    if new == nil, !isRead, file != nil {
      waiting.append(command)
      return
    }
    // A file that opens later gives this and what it had, so it's read then.
    held = new
    waiting = []
    save(new)
  }

  /// What the part tells the rest of the app, besides what its own pages read.
  public func fill(_ snapshot: inout Snapshot) {
    write(into: &snapshot.own)
    tell(&snapshot)
  }

  func tell(_ snapshot: inout Snapshot) {}

  public func write(into own: inout OwnState) {
    read()
    own[key] = changed(held, by: waiting) ?? held
  }

  public func forget() {
    held = nil
    waiting = []
    isRead = false
  }

  private func save(_ value: Value?) {
    if let value { file?.keep(value) } else { file?.drop() }
  }

  /// Nil when none of the commands is this part's. An emptied value is a change like any other.
  private func changed(_ value: Value?, by commands: [OwnCommand]) -> Value?? {
    var own = OwnState()
    own[key] = value
    var isTaken = false
    for command in commands where change(&own, command) { isTaken = true }
    return isTaken ? .some(own[key]) : nil
  }

  /// A file that can't be read yet is asked again, never taken for one that isn't there.
  private func read() {
    guard !isRead, let file else { return }
    switch file.read() {
    case .none: held = nil
    case .kept(let value): held = value
    case .unread: return
    }
    isRead = true
    guard !waiting.isEmpty, let new = changed(held, by: waiting) else { return }
    held = new
    waiting = []
    save(new)
  }
}
