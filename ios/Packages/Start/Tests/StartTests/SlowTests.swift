import Foundation
import Promises
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

/// An iPhone that's slow at everything, as an old one is just after a restart.
@Suite struct SlowTests {
  private let hours = UsualHours(every: .init(lock: TimeOfDay(23, 0), unlock: TimeOfDay(7, 0)))

  private var slow: Phone {
    var phone = Phone()
    phone.isEarlier = false
    phone.earlier = .nothing
    phone.backup = SettingsCopy(usual: hours, rules: NightRules(), daytime: [], phone: "old")
    phone.planTakes = .seconds(2)
    phone.settingsTake = .seconds(2)
    return phone
  }

  @Test func aPlanThatIsLateIsNotKnownYetAndNeverNone() async throws {
    let pretend = PretendStart(slow)
    let starter = Starter(pretend)
    let first = await starter.start(at: now, in: calendar)
    // The lock waited for its settings, and has them.
    #expect(first.lock?.usual() == hours)
    #expect(first.plan == nil && first.reading == [.plan, .messages])
    #expect(!first.off.contains(.plan) && !first.off.contains(.messages))
    #expect(!first.maySetUp)

    let all = try #require(await starter.rest(at: now, in: calendar))
    #expect(all.plan != nil && all.messages != nil && all.reading.isEmpty && all.maySetUp)
    #expect(pretend.asked.filter { $0 == "plan" }.count == 1)
    #expect(await starter.rest(at: now, in: calendar) == nil)
  }

  @MainActor @Test func pagesWaitForThePlan() async {
    let host = AppHost(
      Starter(PretendStart(slow)), phone: Deaf(), sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    #expect(!host.isKnown)
    await host.fillIn()
    #expect(host.isKnown && host.snapshot().plan != nil)
  }
}

private struct Deaf: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async {}
  func text(_ number: String) async {}
  func open(_ link: URL) async {}
  func share(_ shared: Shared) async {}
}
