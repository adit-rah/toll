import Foundation
import Synchronization

@testable import SavedFiles

/// A phone with everything on it that deleting has to reach.
final class PretendPhone: ErasingPhone {
  struct Kept {
    var left = Set(Erased.allCases)
    var boxKeys = true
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
      if what == .keychain, !keepingBox { kept.boxKeys = false }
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

  func closeBox() async -> Bool {
    step("closeBox") { kept in
      guard kept.boxKeys else { return true }
      kept.closing = true
      return Self.close(&kept)
    }
  }

  func finishClosingBox() async -> Bool {
    step("finishClosingBox") { $0.closing ? Self.close(&$0) : true }
  }

  func forgetClosingBox() async -> Bool {
    step("forgetClosingBox") { kept in
      kept.closing = false
      kept.boxKeys = false
      return true
    }
  }

  private static func close(_ kept: inout Kept) -> Bool {
    // Without its keys nobody can close it.
    guard kept.isOnline, kept.boxKeys else { return false }
    kept.closing = false
    kept.boxKeys = false
    kept.left.remove(.box)
    return true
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
  func names(of what: Erased) async -> [String]? { await phone.names(of: what) }
  func erase(_ what: Erased, named: [String]) async -> Bool {
    await phone.erase(what, named: named)
  }
  func lookAgain(keepingBox: Bool) async -> Set<Erased> {
    await phone.lookAgain(keepingBox: keepingBox)
  }
  func closeBox() async -> Bool { await phone.closeBox() }
  func finishClosingBox() async -> Bool { await phone.finishClosingBox() }
  func forgetClosingBox() async -> Bool { await phone.forgetClosingBox() }
}
