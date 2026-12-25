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

  init(
    _ part: String, in saved: Saved, _ context: PartContext,
    change: @escaping (inout OwnState, OwnCommand) -> Bool
  ) {
    self.part = part
    self.change = change
    file = context.kept.flatMap { AnswersFile(saved, kept: $0, disk: context.disk) }
  }

  /// The pages' own key for it has the part's name.
  private var key: OwnKey<Value> { OwnKey(part) }

  public func carryOut(_ command: OwnCommand) {
    read()
    var own = OwnState()
    own[key] = held
    guard change(&own, command), let new = own[key] else { return }
    held = new
    // A file that opens later must not replace what was just answered.
    isRead = true
    file?.keep(new)
  }

  public func write(into own: inout OwnState) {
    read()
    if let held { own[key] = held }
  }

  public func forget() {
    held = nil
    isRead = false
  }

  /// A file that can't be read yet is asked again, never taken for one that isn't there.
  private func read() {
    guard !isRead, let file else { return }
    switch file.read() {
    case .none: isRead = true
    case .kept(let value):
      held = value
      isRead = true
    case .unread: break
    }
  }
}
