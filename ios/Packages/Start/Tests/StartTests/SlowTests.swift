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

  private let planRead = Gate()

  private var slow: Phone {
    var phone = Phone()
    phone.isEarlier = false
    phone.earlier = .nothing
    phone.backup = SettingsCopy(usual: hours, rules: NightRules(), daytime: [], phone: "old")
    phone.planWaits = planRead
    phone.settingsTake = .seconds(2)
    phone.planFile = .aPlan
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
    #expect(!first.maySetUp && first.planState(at: now) == .reading)
    planRead.open()

    let all = try #require(await starter.rest(at: now, in: calendar))
    #expect(all.plan != nil && all.messages != nil && all.reading.isEmpty && !all.maySetUp)
    guard case .here = all.planState(at: now) else {
      Issue.record("\(all.planState(at: now))")
      return
    }
    #expect(pretend.asked.filter { $0 == "plan" }.count == 1)
    #expect(await starter.rest(at: now, in: calendar) == nil)
  }

  @MainActor @Test func pagesWaitForThePlan() async {
    let host = AppHost(
      Starter(PretendStart(slow)), phone: Deaf(), keepers: [], sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    #expect(!host.isKnown)
    planRead.open()
    await host.fillIn()
    #expect(host.isKnown && host.snapshot().plan != nil)
  }

  @MainActor @Test func aPlanThatCantBeReadIsNotNone() async throws {
    var phone = Phone()
    phone.planFile = .unreadable
    let pretend = PretendStart(phone)
    let host = AppHost(
      Starter(pretend), phone: Deaf(), keepers: [], sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    #expect(host.snapshot().planState == .unreadable)
    #expect(host.started.maySetUp == false)
    #expect(host.started.lock != nil)

    let starts = pretend.asked.filter { $0 == "folders" }.count
    _ = await host.carryOut(.send(.own(try OwnCommand("app", "tryAgain"))))
    #expect(pretend.asked.filter { $0 == "folders" }.count == starts + 1)
    // A file that had stopped the app is let go before it's asked for.
    let later = pretend.asked.drop { $0 != "read again" }
    #expect(later.contains("folders"))
  }

  @Test func onlyWithNoPlanMayOneBeSetUp() async {
    for (file, may) in [(Phone.PlanFile.nothing, true), (.aPlan, false), (.unreadable, false)] {
      var phone = Phone()
      phone.planFile = file
      let app = await Starter(PretendStart(phone)).start(at: now, in: calendar)
      #expect(app.maySetUp == may, "\(file)")
    }
  }
}

private struct Deaf: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { true }
  func text(_ number: String) async -> Bool { true }
  func open(_ link: URL) async -> Bool { true }
  func share(_ shared: Shared) async {}
}
