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
  /// Said while the file couldn't be opened. There's one day at a time, so all of it is the newest.
  private var isNewer = false

  public init(_ context: PartContext) {
    file = context.kept.flatMap { AnswersFile(.roughDay, kept: $0, files: context.files) }
  }

  public func carryOut(_ command: OwnCommand) {
    var own = OwnState()
    guard own.keepRoughDay(command) else { return }
    read()
    kept = Kept(day: own[.roughDay])
    isNewer = !isRead
    file?.keep(kept)
  }

  public func write(into own: inout OwnState) {
    read()
    own[.roughDay] = kept.day
  }

  public func forget() {
    kept = Kept()
    isRead = false
    isNewer = false
  }

  /// A file that can't be read yet is asked again, never taken for one that isn't there.
  private func read() {
    guard !isRead, let file else { return }
    switch file.read() {
    case .none: break
    case .kept(let held): if !isNewer { kept = held }
    case .unread: return
    }
    isRead = true
    if isNewer { file.keep(kept) }
    isNewer = false
  }
}
