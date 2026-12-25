import CantSleepPages
import Foundation
import SavedFiles

/// What the night pages keep, in one file that stays out of backups.
@MainActor public final class NightChoices {
  public struct Kept: Codable, Sendable, Equatable {
    public var callFirst: SomeoneToCall?
    public var topic: VoiceTopic?

    public init(callFirst: SomeoneToCall? = nil, topic: VoiceTopic? = nil) {
      self.callFirst = callFirst
      self.topic = topic
    }
  }

  private let file: AnswersFile<Kept>?
  private var held = Kept()
  private var isRead = false
  /// Someone was taken away and the file still has them.
  private var isOwed = false

  /// `kept` is nil on a phone whose folders can't be had: choices then last until the app closes.
  public init(kept: URL?, files: any Filing) {
    file = kept.flatMap { AnswersFile(.night, kept: $0, files: files) }
  }

  public convenience init(kept: URL?, disk: any Disk = PhoneDisk()) {
    self.init(kept: kept, files: PlainFiles(disk))
  }

  public var value: Kept {
    read()
    if isOwed { keepOnlyWhatIsHeld() }
    return held
  }

  public func keep(topic: VoiceTopic) {
    read()
    held.topic = topic
    if isOwed { keepOnlyWhatIsHeld() } else { file?.keep(held) }
  }

  /// Nil forgets them. Whoever was there before is gone from the phone, not only out of use.
  public func keep(callFirst person: SomeoneToCall?) {
    read()
    held.callFirst = person
    keepOnlyWhatIsHeld()
  }

  private func keepOnlyWhatIsHeld() {
    guard let file else { return }
    isOwed = !file.keepOnly(held)
  }

  func forget() {
    held = Kept()
    isRead = false
    isOwed = false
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
