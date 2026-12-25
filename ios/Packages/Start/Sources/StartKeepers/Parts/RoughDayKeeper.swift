import BadNightPages
import Foundation
import Promises
import SavedFiles
import Start

/// That last night was bad, until they've slept.
@MainActor public final class RoughDayKeeper: Keeper, MadePart {
  /// `day` is nil once it's over.
  public struct Kept: Codable, Sendable, Equatable {
    public var day: RoughDay?
    public init(day: RoughDay? = nil) { self.day = day }
  }

  public let part = OwnKey<RoughDay>.roughDay.id
  public var changed: () -> Void = {}
  private let file: AnswersFile<Kept>?
  private var kept = Kept()
  private var isRead = false

  public init(_ context: PartContext) {
    file = context.kept.flatMap { AnswersFile(.roughDay, kept: $0, files: context.files) }
  }

  public func carryOut(_ command: OwnCommand) {
    var own = OwnState()
    guard own.keepRoughDay(command) else { return }
    kept = Kept(day: own[.roughDay])
    // A file that opens later must not replace what was just answered.
    isRead = true
    file?.keep(kept)
  }

  public func write(into own: inout OwnState) {
    read()
    own[.roughDay] = kept.day
  }

  public func forget() {
    kept = Kept()
    isRead = false
  }

  /// A file that can't be read yet is asked again, never taken for one that isn't there.
  private func read() {
    guard !isRead, let file else { return }
    switch file.read() {
    case .none: break
    case .kept(let held): kept = held
    case .unread: return
    }
    isRead = true
  }
}
