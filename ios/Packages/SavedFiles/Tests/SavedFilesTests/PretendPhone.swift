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
    /// iCloud hasn't brought them.
    var hasNoKeys = false
    /// Friends was set up here again.
    var hasFriends = false
    var isOnline = true
    /// These fail until they're taken out.
    var stuck: Set<Erased> = []
    var done: [String] = []
    /// It dies before this many steps are done.
    var dies: Int?
    /// A closing that was begun and isn't over.
    var closing = false
    /// A timer that had just gone off locks again while files are being erased.
    var locksAgain = false
    var isLocked = true
    /// iPhone won't clear what holds apps shut.
    var neverOpens = false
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
  private var isDead: Bool { now.dies.map { now.done.count >= $0 } ?? false }

  func erase(_ what: Erased, keepingBox: Bool) async -> Bool {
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
      if what == .keychain, !keepingBox { kept.ownKey = false }
      kept.left.remove(what)
      return true
    }
  }

  func lookAgain(keepingBox: Bool) async -> Set<Erased> {
    var left: Set<Erased> = []
    let isOpen = step("lookAgain") { kept in
      if kept.neverOpens { return false }
      kept.isLocked = false
      return true
    }
    if !isOpen { left.insert(.locks) }
    for what in [Erased.files, .keychain] where await !erase(what, keepingBox: keepingBox) {
      left.insert(what)
    }
    return left
  }

  func closeBox(takingOver: Bool) async -> BoxAnswer {
    answer(takingOver ? "takeOver" : "closeBox") { kept in
      guard kept.boxKeys else { return .closed }
      kept.closing = true
      if takingOver, kept.isOnline { kept.isElsewhere = false }
      return Self.close(&kept)
    }
  }

  func finishClosingBox() async -> BoxAnswer {
    answer("finishClosingBox") { $0.closing ? Self.close(&$0) : .closed }
  }

  func hasFriends() async -> Bool { now.hasFriends }

  private func answer(_ name: String, _ body: (inout Kept) -> BoxAnswer) -> BoxAnswer {
    var answer = BoxAnswer.waiting
    _ = step(name) { kept in
      answer = body(&kept)
      if answer.isKnown { kept.ownKey = false }
      return true
    }
    return answer
  }

  private static func close(_ kept: inout Kept) -> BoxAnswer {
    // Without its keys nobody can ask.
    guard kept.boxKeys, !kept.hasNoKeys else { return .noKeys }
    guard kept.isOnline else { return .waiting }
    kept.closing = false
    kept.left.remove(.box)
    if kept.isElsewhere { return .elsewhere }
    kept.boxKeys = false
    return .closed
  }
}

/// The same phone, with something else going on after a step.
struct BusyPhone: ErasingPhone {
  let phone: PretendPhone
  let after: @Sendable (Erased) -> Void

  func erase(_ what: Erased, keepingBox: Bool) async -> Bool {
    let isGone = await phone.erase(what, keepingBox: keepingBox)
    after(what)
    return isGone
  }
  func lookAgain(keepingBox: Bool) async -> Set<Erased> {
    await phone.lookAgain(keepingBox: keepingBox)
  }
  func closeBox(takingOver: Bool) async -> BoxAnswer {
    await phone.closeBox(takingOver: takingOver)
  }
  func finishClosingBox() async -> BoxAnswer { await phone.finishClosingBox() }
  func hasFriends() async -> Bool { await phone.hasFriends() }
}
