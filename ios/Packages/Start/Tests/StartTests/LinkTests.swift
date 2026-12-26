import Foundation
import Promises
import Testing

@testable import Start

@MainActor struct LinkTests {
  @Test func aWidgetsTapThatStartsTheAppIsOpenedOnceThePagesAreUp() async throws {
    var phone = Phone()
    phone.seat = .standIn
    let host = AppHost(
      Starter(PretendStart(phone)), phone: Silently(), keepers: [], sky: .toronto,
      clock: { .distantPast }, calendar: { .current })

    host.heard(link: try #require(URL(string: "widget:tonight")))
    #expect(host.takeLinked() == nil)

    await host.refresh()
    await host.fillIn()
    #expect(host.takeLinked() == PageID("tonight"))
    #expect(host.takeLinked() == nil)
  }
}
