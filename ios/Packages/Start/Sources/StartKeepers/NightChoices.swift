import CantSleepPages
import Foundation
import SavedFiles

/// What the night pages keep, in one file that stays out of backups.
@MainActor public final class NightChoices {
  public struct Kept: Codable, Sendable, Equatable {
    public var callFirst: SomeoneToCall?
    public var topic: VoiceTopic?
  }

  private let file: AnswersFile<Kept>?
  private var held = Kept()
  private var isRead = false

  /// `kept` is nil on a phone whose folders can't be had: choices then last until the app closes.
  public init(kept: URL?, disk: any Disk = PhoneDisk()) {
    file = kept.flatMap { AnswersFile(.night, kept: $0, disk: disk) }
  }

  public var value: Kept {
    read()
    return held
  }

  public func change(_ edit: (inout Kept) -> Void) {
    read()
    edit(&held)
    file?.keep(held)
  }

  func forget() {
    held = Kept()
    isRead = false
  }

  /// Again until it can be read, so that a locked phone's file is never taken for none.
  private func read() {
    guard !isRead, let file else { return }
    switch file.read() {
    case .none: isRead = true
    case .kept(let kept):
      held = kept
      isRead = true
    case .unread: break
    }
  }
}
