import Foundation
import Promises
import Testing

@testable import Messages

struct TapTests {
  @Test func aTapOpensItsPageAndAButtonSendsItsCommand() throws {
    let commands = try [AppCommand.lock(.skipTonight)].map { try JSONEncoder().encode($0) }
    #expect(
      NotificationTap.command(button: nil, opens: "lock-later", commands: commands)
        == .open(PageID("lock-later")))
    #expect(
      NotificationTap.command(button: 0, opens: "lock-later", commands: commands)
        == .lock(.skipTonight))
    #expect(NotificationTap.command(button: 2, opens: "tonight", commands: commands) == nil)
  }
}
