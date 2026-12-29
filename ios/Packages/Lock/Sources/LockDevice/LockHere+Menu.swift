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
