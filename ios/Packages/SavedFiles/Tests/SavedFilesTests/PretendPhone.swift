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

  func boxes() async -> Set<String>? {
    if isDead { return nil }
    return now.boxKeys ? [Self.box] : []
  }

  func close(_ boxes: Set<String>) async -> [String: BoxAnswer] {
    answer("close", boxes) { kept in
      kept.closing = true
      return Self.close(&kept)
    }
  }

  func goOnClosing(_ boxes: Set<String>) async -> [String: BoxAnswer] {
    now.hasFriends ? [:] : answer("goOnClosing", boxes) { $0.closing ? Self.close(&$0) : .closed }
  }

  func letGo() async -> Bool {
    step("letGo") { kept in
      if !kept.hasFriends { kept.ownKey = false }
      return true
    }
  }

  private func answer(
    _ name: String, _ boxes: Set<String>, _ body: (inout Kept) -> BoxAnswer
  ) -> [String: BoxAnswer] {
    var answers: [String: BoxAnswer] = [:]
    _ = step(name) { kept in
      if boxes.contains(Self.box) {
        answers[Self.box] = body(&kept)
        if answers[Self.box]?.isKnown == true { kept.left.remove(.box) }
      } else {
        kept.left.remove(.box)
      }
      return true
    }
    return answers
  }

  private static func close(_ kept: inout Kept) -> BoxAnswer {
    // Without its keys nobody can ask.
    if kept.hasNoKeys { return .noKeys }
    // The post office keeps a mark of a box it closed.
    guard kept.boxKeys else { return .closed }
    guard kept.isOnline else { return .waiting }
    if kept.isElsewhere { return .elsewhere }
    kept.closing = false
    kept.boxKeys = false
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
  func lookAgain() async -> Set<Erased> {
    await phone.lookAgain()
  }
  func boxes() async -> Set<String>? { await phone.boxes() }
  func close(_ boxes: Set<String>) async -> [String: BoxAnswer] { await phone.close(boxes) }
  func goOnClosing(_ boxes: Set<String>) async -> [String: BoxAnswer] {
    await phone.goOnClosing(boxes)
  }
  func letGo() async -> Bool { await phone.letGo() }
}
