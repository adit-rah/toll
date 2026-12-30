import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// What a page may say before anything has looked at the lock. "Not locked" only when it's sure.
@Suite(.serialized) struct SavedShutTests {
  enum Left: CaseIterable, Sendable {
    case shut, open, letOut, unread, lost, broken, aPartLost, shutWithAPartLost, earlier, never,
      newerShut, newerOpen

    var says: Bool? {
      switch self {
      case .shut, .shutWithAPartLost, .newerShut: true
      case .open, .letOut, .never: false
      case .unread, .lost, .broken, .aPartLost, .earlier, .newerOpen: nil
      }
    }
  }

  @Test(arguments: Left.allCases) func onlyWhatsSure(_ left: Left) async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let turn = OneAtATime()
    let monitor = phone.program(turn, isApp: false)
    let isAtNight = ![.open, .aPartLost, .newerOpen].contains(left)
    if isAtNight { await monitor.ask(nil, .place, at: phone.goes(to: day + 9 * 3600 + 2400)) }
    func edit(_ change: (inout [String: Any], inout [String: Any]) -> Void) throws {
      let data = try #require(phone.within { $0.files[LockFiles.book] })
      var file = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
      var book = try #require(file["value"] as? [String: Any])
      change(&file, &book)
      file["value"] = book
      let new = try JSONSerialization.data(withJSONObject: file)
      phone.within { $0.files[LockFiles.book] = new }
    }
    switch left {
    case .shut, .open: break
    case .letOut: await monitor.ask(.unlock(.urgent), .tap, at: phone.within { $0.now } + 60)
    case .unread: phone.within { $0.saved = .unreadable }
    case .lost: phone.within { $0.files[LockFiles.book] = nil }
    case .broken: phone.within { $0.files[LockFiles.book] = Data("{".utf8) }
    case .aPartLost, .shutWithAPartLost: try edit { $1["pause"] = "?" }
    case .earlier, .never:
      phone.within {
        $0.files = [:]
        $0.shields = [:]
        $0.timers = [:]
        $0.saved = left == .earlier ? .earlier : .nothing
      }
    case .newerShut, .newerOpen: try edit { file, _ in file["schema"] = LockFiles.schema + 1 }
    }
    // Whoever has the file to itself keeps nobody waiting.
    let app = phone.program(turn, isApp: true)
    let isDone = await isDoneAnyway {
      await onAThread { turn.alone { #expect(app.savedShut == left.says) } }
    }
    #expect(isDone)
  }
}
