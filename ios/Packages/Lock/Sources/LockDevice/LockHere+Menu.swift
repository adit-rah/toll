import Foundation
import LockRules
import Promises

/// The menu on a locked app.
extension LockHere {
  /// `one` is iPhone's own word for that app or site.
  public static func tap(_ line: LockedMenuLine, in one: (any Encodable)?) -> LockAnswer? {
    let answer = tap(one, line.command)
    // It has no other way to tell the app that's about to open.
    if line == .second { SharedFolder().map { LockFiles(disk: $0).leaveLine(at: Date()) } }
    return answer
  }

  /// The app has a way out of its own beside this one. A locked app has only the lock, which may be waiting for
  /// a file that's never written. So whoever wants out there waits a second for it too, and then apps open
  /// without it. No answer is what they get then, unless the lock has one by now.
  func answer(
    _ wake: LockWake, _ command: LockCommand?, _ places: [UUID: Bool] = [:],
    tapped: Tapped? = nil, answersFirst: Bool = false, heard: Tap? = nil
  ) -> (LockAnswer?, isUnfinished: Bool) {
    let heard = heard ?? tap(at: Date())
    let look = { @Sendable in
      run(wake, command, places, tapped: tapped, answersFirst: answersFirst, heard: heard)
    }
    guard wake == .tap, let command, command.isWayOut else { return look() }
    let asked = Aside(look)
    if let inTime = asked.value(within: LockNumbers.outPatience) { return inTime }
    _ = wayOut()?.open(at: heard.at, in: .current, command)
    return asked.value(within: 0) ?? (nil, false)
  }

  private func wayOut() -> BareWayOut? {
    guard let lock = lock(asksAccess: false) else { return nil }
    return BareWayOut(
      lock.screenTime, clock: { lock.clock(since: Date()) },
      disk: { self.lock(asksAccess: false)?.files?.disk }, alone: alone,
      look: { _ = Aside { _ = run(.place) } },
      forget: {
        lastBook?.used.again()
        _ = Aside { self.lock(asksAccess: false)?.files?.disk.remove(LockFiles.answer) }
      })
  }

  /// Whether the menu's second line is what opened the app. True once for each tap.
  public static func takeLine(at now: Date) -> Bool {
    SharedFolder().map { LockFiles(disk: $0).takeLine(at: now) } ?? false
  }
}

extension LockFiles {
  func leaveLine(at now: Date) {
    _ = disk.put(Data("\(Int(now.timeIntervalSince1970))".utf8), at: Self.line)
  }

  /// One that's too old was left when the app never came up, and means nothing by now.
  func takeLine(at now: Date) -> Bool {
    guard case .data(let data) = disk.look(at: Self.line) else { return false }
    disk.remove(Self.line)
    guard let at = TimeInterval(String(decoding: data, as: UTF8.self)) else { return false }
    return abs(now.timeIntervalSince1970 - at) <= LockNumbers.lineLasts
  }
}
