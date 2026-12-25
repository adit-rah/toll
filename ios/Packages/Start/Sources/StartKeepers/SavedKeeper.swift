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
  /// Answers for a list that couldn't be read yet.
  private var waiting: [OwnCommand] = []

  init(
    _ part: String, in saved: Saved, _ context: PartContext, addsToWhatIsHeld: Bool = false,
    change: @escaping (inout OwnState, OwnCommand) -> Bool
  ) {
    self.part = part
    self.change = change
    self.addsToWhatIsHeld = addsToWhatIsHeld
    file = context.kept.flatMap { AnswersFile(saved, kept: $0, disk: context.disk) }
  }

  /// The pages' own key for it has the part's name.
  private var key: OwnKey<Value> { OwnKey(part) }

  public func carryOut(_ command: OwnCommand) {
    read()
    // One entry written over a list that can't be read would be all that's left of the list.
    if addsToWhatIsHeld, !isRead, file != nil {
      waiting.append(command)
      return
    }
    guard let new = changed(held, by: [command]) else { return }
    held = new
    // A file that opens later must not replace what was just answered.
    isRead = true
    file?.keep(new)
  }

  public func write(into own: inout OwnState) {
    read()
    if let shown = changed(held, by: waiting) { own[key] = shown }
  }

  public func forget() {
    held = nil
    waiting = []
    isRead = false
  }

  private func changed(_ value: Value?, by commands: [OwnCommand]) -> Value? {
    var own = OwnState()
    own[key] = value
    for command in commands { _ = change(&own, command) }
    return own[key]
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
    file.keep(new)
  }
}
