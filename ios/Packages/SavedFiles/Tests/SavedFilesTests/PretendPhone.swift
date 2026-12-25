import Foundation
import Synchronization

@testable import SavedFiles

/// A phone with everything on it that deleting has to reach.
final class PretendPhone: ErasingPhone {
  struct Kept {
    var left = Set(Erased.allCases)
    /// What the box has in iCloud.
    var boxKeys = true
    /// This iPhone's own key to it.
    var ownKey = true
    /// The server says another iPhone has it.
    var isElsewhere = false
    /// It has said so before.
    var wasElsewhere = false
    /// iCloud hasn't brought them.
    var hasNoKeys = false
    var isOnline = true
    /// These fail until they're taken out.
    var stuck: Set<Erased> = []
    var done: [String] = []
    /// It dies before this many steps are done.
    var dies: Int?
    /// It's written down that the box is to be closed.
    var closing = false
    /// A timer that had just gone off locks again while files are being erased.
    var locksAgain = false
    var isLocked = true
    /// iPhone won't clear what holds apps shut.
    var neverOpens = false
    /// Reminders by name. iPhone can't tell them while `isNameless`.
    var reminders = ["old"]
    var isNameless = false
  }
  let kept = Mutex(Kept())
  let folders: Folders
  let disk: any Disk

  init(folders: Folders, disk: any Disk) {
    self.folders = folders
    self.disk = disk
  }

  func change(_ body: (inout Kept) -> Void) { kept.withLock { body(&$0) } }
  var now: Kept { kept.withLock { $0 } }

  private func step(_ name: String, _ body: (inout Kept) -> Bool) -> Bool {
    kept.withLock { kept in
      if let dies = kept.dies, kept.done.count >= dies { return false }
      kept.done.append(name)
      return body(&kept)
    }
  }
  /// The only box there is.
  static let box = "a"
  private var isDead: Bool { now.dies.map { now.done.count >= $0 } ?? false }

  func erase(_ what: Erased) async -> Bool {
    if what == .files, !isDead, !now.stuck.contains(.files) {
      guard folders.erase(disk: disk) else { return false }
    }
    return step(what.rawValue) { kept in
      if kept.stuck.contains(what) { return false }
      if what == .locks { kept.isLocked = false }
      if what == .files, kept.locksAgain {
        kept.isLocked = true
        kept.locksAgain = false
      }
      kept.left.remove(what)
      if what == .notifications { kept.reminders = [] }
      return true
    }
  }

  func names(of what: Erased) async -> [String]? {
    let kept = now
    if kept.isNameless { return nil }
    return what == .notifications ? kept.reminders : ["one"]
  }

  func erase(_ what: Erased, named: [String]) async -> Bool {
    step(what.rawValue) { kept in
      if kept.stuck.contains(what) { return false }
      if what == .notifications { kept.reminders.removeAll(where: named.contains) }
      kept.left.remove(what)
      return true
    }
  }

  func lookAgain() async -> Set<Erased> {
    var left: Set<Erased> = []
    let isOpen = step("lookAgain") { kept in
      if kept.neverOpens { return false }
      kept.isLocked = false
      return true
    }
    if !isOpen { left.insert(.locks) }
    for what in [Erased.files, .keychain] where await !erase(what) {
      left.insert(what)
    }
    return left
  }

  func deleteBoxes() async -> [String: BoxAnswer]? {
    answer("deleteBoxes") { kept in
      if kept.boxKeys { kept.closing = true }
    }
  }
  func goOnClosing() async -> [String: BoxAnswer]? { answer("goOnClosing") { _ in } }

  private func answer(_ name: String, _ begin: (inout Kept) -> Void) -> [String: BoxAnswer]? {
    var answers: [String: BoxAnswer]?
    _ = step(name) { kept in
      begin(&kept)
      answers = kept.closing ? [Self.box: Self.close(&kept)] : [:]
      if !kept.closing { kept.left.remove(.box) }
      return true
    }
    return answers
  }

  private static func close(_ kept: inout Kept) -> BoxAnswer {
    // Without its keys nobody can ask.
    if kept.hasNoKeys { return .noKeys }
    if kept.isElsewhere, kept.isOnline || kept.wasElsewhere {
      kept.wasElsewhere = true
      return .elsewhere
    }
    guard kept.isOnline else { return .waiting }
    kept.closing = false
    kept.boxKeys = false
    kept.ownKey = false
    return .closed
  }
}

/// The same phone, with something else going on after a step.
struct BusyPhone: ErasingPhone {
  let phone: PretendPhone
  let after: @Sendable (Erased) -> Void

  func erase(_ what: Erased) async -> Bool {
    let isGone = await phone.erase(what)
    after(what)
    return isGone
  }
  func names(of what: Erased) async -> [String]? { await phone.names(of: what) }
  func erase(_ what: Erased, named: [String]) async -> Bool {
    await phone.erase(what, named: named)
  }
  func lookAgain() async -> Set<Erased> {
    await phone.lookAgain()
  }
  func deleteBoxes() async -> [String: BoxAnswer]? { await phone.deleteBoxes() }
  func goOnClosing() async -> [String: BoxAnswer]? { await phone.goOnClosing() }
}
