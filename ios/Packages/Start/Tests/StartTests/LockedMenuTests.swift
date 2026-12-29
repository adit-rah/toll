import Foundation
import Promises
import Synchronization
import Testing

@testable import Start

/// "I can't sleep" in the menu on a locked app brings the app to its own page.
@MainActor struct LockedMenuTests {
  @Test func thePageOpensOnceAndNotAgain() async throws {
    let phone = PretendStart(Phone())
    let host = AppHost(
      Starter(phone), phone: Silently(), keepers: [], sky: .toronto,
      clock: { .distantPast }, calendar: { .current })
    await open(host)
    #expect(host.toOpen == nil)

    phone.isFromMenu.withLock { $0 = true }
    await open(host)
    #expect(host.toOpen != nil)
    host.toOpen = nil
    await open(host)
    #expect(host.toOpen == nil)
  }

  @Test func byDayItGoesOnToTheFiveMinutes() {
    func page(_ isNightsOwn: Bool?) -> PageID {
      AppHost.pageFromLockedMenu(
        LockStatus(
          .locked(Locked(since: .distantPast)), span: nil, apps: 6, unlocksLeft: 1, version: 5,
          isNightsOwn: isNightsOwn))
    }
    #expect(page(true) == PageID("cant-sleep") && page(nil) == PageID("cant-sleep"))
    #expect(page(false) == PageID("unlock"))
  }

  private func open(_ host: AppHost) async {
    await host.refresh()
    await host.fillIn()
    host.openWhatIsDue()
  }
}
