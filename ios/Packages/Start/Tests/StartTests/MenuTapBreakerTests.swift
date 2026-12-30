import Foundation
import Promises
import Testing

@testable import Start

private struct Silent: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// "I can't sleep" in the menu on a locked app, with the app read twice at once: at its launch, and as
/// it comes to the front.
@MainActor @Suite struct MenuTapBreakerTests {
  @Test(arguments: [1, 2, 3]) func theTapOpensItsPageOnce(reads: Int) async {
    let phone = PretendStart(Phone())
    phone.isFromMenu.withLock { $0 = true }
    let host = AppHost(
      Starter(phone), phone: Silent(), keepers: [], sky: .toronto, clock: { .distantPast },
      calendar: { .current })
    var opened = 0
    let all = (0..<reads).map { _ in
      Task {
        await host.refresh()
        await host.fillIn()
        host.openWhatIsDue()
        guard host.toOpen != nil else { return }
        host.toOpen = nil
        opened += 1
      }
    }
    for one in all { await one.value }
    #expect(opened == 1)
  }
}
