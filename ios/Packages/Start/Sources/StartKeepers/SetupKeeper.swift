import Foundation
import HealthPages
import Promises
import SavedFiles
import SetupPages
import Start

/// How far someone is in setup, and their answers.
@MainActor public final class SetupKeeper: Keeper {
  public let part = "setup"
  public var changed: () -> Void = {}
  private let file: AnswersFile<SetupKept>?
  private var kept: SetupKept?
  private var isRead = false

  public init(kept folder: URL?, files: any Filing) {
    file = folder.flatMap { AnswersFile(.setup, kept: $0, files: files) }
  }

  public convenience init(kept folder: URL?, disk: any Disk = PhoneDisk()) {
    self.init(kept: folder, files: PlainFiles(disk))
  }

  public func carryOut(_ command: OwnCommand) {
    var own = OwnState()
    guard own.keepSetup(command), let new = own[.setup] else { return }
    read()
    // A file that opens later gives this and what it had, so it's read then.
    kept = new
    file?.keep(new)
  }

  public func write(into own: inout OwnState) {
    read()
    guard let kept else { return }
    own[.setup] = kept
    if kept.isHalfway { own[.setupHalfway] = true }
  }

  public func holdsBackMessages(_ snapshot: Snapshot) -> Bool {
    !Setup.unfinished(snapshot).isEmpty
  }

  public func forget() {
    kept = nil
    isRead = false
  }

  /// A file that can't be read yet is asked again, never taken for one that isn't there.
  private func read() {
    guard !isRead, let file else { return }
    switch file.read() {
    case .none: isRead = true
    case .kept(let held):
      kept = held
      isRead = true
    case .unread: break
    }
  }
}

/// That the health question was asked, and never what was answered.
@MainActor public final class HealthKeeper: Keeper {
  public let part = "health"
  public var changed: () -> Void = {}
  private let file: AnswersFile<HealthKept>?
  private var kept: HealthKept?
  private var isRead = false
  private var isUnread = false

  public init(kept folder: URL?, files: any Filing) {
    file = folder.flatMap { AnswersFile(.health, kept: $0, files: files) }
  }

  public convenience init(kept folder: URL?, disk: any Disk = PhoneDisk()) {
    self.init(kept: folder, files: PlainFiles(disk))
  }

  public func carryOut(_ command: OwnCommand) {
    var own = OwnState()
    guard own.keepHealth(command), let new = own[.health] else { return }
    keep(new)
  }

  private func keep(_ new: HealthKept) {
    read()
    kept = new
    isUnread = false
    file?.keep(new)
  }

  public func due(in snapshot: Snapshot) -> PageID? {
    guard Health.shouldAskSigns(snapshot) else { return nil }
    var new = snapshot.own[.health] ?? HealthKept()
    new.askedWhatHappensAtNight()
    keep(new)
    return .healthSigns
  }

  public func write(into own: inout OwnState) {
    read()
    if let kept { own[.health] = kept } else if isUnread { own[.health] = .unread }
    // Everyone is asked about the signs, and home says so until they have been.
    if isRead, kept?.asked != true { own[OwnKey<Bool>("signsNotAsked")] = true }
  }

  public func forget() {
    kept = nil
    isRead = false
    isUnread = false
  }

  private func read() {
    guard !isRead, let file else { return }
    switch file.read() {
    case .none:
      isRead = true
      isUnread = false
    case .kept(let held):
      kept = held
      isRead = true
      isUnread = false
    case .unread: isUnread = kept == nil
    }
  }
}
