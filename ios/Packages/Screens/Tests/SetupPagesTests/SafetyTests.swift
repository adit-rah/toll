import Foundation
import Promises
import TellUsPages
import Testing

@testable import SetupPages

/// Who may be offered an earlier lock. All of it is asked of the real plan, for someone whose nights
/// would bring that offer within a week.
@Suite struct SafetyTests {
  /// Asleep at 12:40 am, up at 7:00 am, through setup as far as the plan, with these ticked.
  static func shortSleeper(_ ticks: [KeptUpBy], often: String? = nil) async -> Phone {
    let phone = await Phone()
    phone.sleeps(.init(0, 40), .init(7))
    await phone.tap("begin")
    await phone.tap("health")
    for tick in ticks { await phone.choose("keeps", tick.rawValue) }
    await phone.tap("answered")
    if let often { await phone.tap("often-\(often)") }
    await finish(phone)
    return phone
  }

  static func finish(_ phone: Phone) async {
    for _ in 0..<8 where phone.page != .firstWindow && phone.page != .tonight {
      switch phone.page {
      case .notTreated: await phone.tap("go-on")
      case .foundTimes: await phone.tap("use-found")
      case .intoBed: await phone.tap("bed-set")
      case .lockTimes, .typeTimes: await phone.tap("use")
      case .whichApps: await phone.chooseApps()
      case .firstPlan: await phone.tap("start")
      default: break
      }
    }
  }

  static func health(_ phone: Phone, _ answers: String...) async {
    await phone.carryOut(.plan(.told(question: "health", answers: answers)))
  }

  /// Without this the tests below would pass for the wrong reason.
  @Test func withNothingTickedAnEarlierLockIsOffered() async {
    let phone = await Self.shortSleeper([])
    #expect(phone.hours?.lock == TimeOfDay(0, 10))
    await Self.health(phone, "no")
    #expect(await phone.live(14).contains { $0.locksEarlier })
  }

  @Test(arguments: ["often", "less", "unsure", nil])
  func troubleSleepingNeverBringsOne(often: String?) async {
    let phone = await Self.shortSleeper([.losesTrack, .troubleSleeping], often: often)
    // Nil left at "How often?" and never came back.
    let done = TellUs.afterSetup(phone.snapshot)
    #expect(phone.page == (often == nil ? .howOften : done))
    #expect(phone.snapshot.situation.contains(.troubleSleeping))
    #expect(phone.snapshot.situation.contains(.justTheLock) == (often == "often"))
    await Self.health(phone, "no")
    #expect(await phone.live(60).allSatisfy { !$0.locksEarlier })
  }

  /// The tick alone is enough, before "Continue" and before the lock is set.
  @Test func theTickIsHeardAtOnce() async {
    let phone = await Phone()
    phone.page = .keepsUp
    await phone.choose("keeps", "troubleSleeping")
    #expect(phone.snapshot.situation.contains(.troubleSleeping))
    #expect(phone.drawn.says.contains("I have trouble sleeping"))
  }

  @Test func tickedLaterItStopsWhatWasAlreadyOnOffer() async {
    let phone = await Self.shortSleeper([])
    await Self.health(phone, "no")
    for _ in 0..<14 where phone.planner.offer(at: phone.now) == nil { _ = await phone.live(1) }
    #expect(phone.planner.offer(at: phone.now)?.change.locksEarlier == true)
    phone.page = .keepsUp
    phone.state = Setup.start(.keepsUp, phone.snapshot)
    await phone.choose("keeps", "troubleSleeping")
    #expect(phone.planner.offer(at: phone.now) == nil)
    #expect(await phone.live(40).allSatisfy { !$0.locksEarlier })
  }

  /// Taking it back takes back how often, too. Only then may the plan offer anything again.
  @Test func untickedItIsGoneAndNothingStaysBehind() async {
    let phone = await Self.shortSleeper([.troubleSleeping], often: "often")
    #expect(phone.snapshot.situation == [.troubleSleeping, .justTheLock])
    phone.page = .keepsUp
    phone.state = Setup.start(.keepsUp, phone.snapshot)
    guard case .choices(_, _, let ticked, _) = phone.drawn.parts.first else {
      Issue.record("no choices")
      return
    }
    #expect(ticked == ["troubleSleeping"])
    await phone.choose("keeps", "troubleSleeping")
    #expect(phone.snapshot.situation.isEmpty)
  }

  /// "Keep the whole plan" is about the plan, and says nothing about how they sleep.
  @Test func keepingTheWholePlanKeepsWhatTheySaid() async {
    let phone = await Self.shortSleeper([.troubleSleeping], often: "often")
    phone.page = .justTheLock
    phone.state = Setup.start(.justTheLock, phone.snapshot)
    await phone.tap("whole-plan")
    #expect(phone.snapshot.situation == [.troubleSleeping, .justTheLock])
  }

  @Test func justTheLockBringsNoOfferAndCanBeTakenBack() async {
    let phone = await Phone()
    phone.sleeps(.init(0, 40), .init(7))
    phone.page = .keepsUp
    await phone.tap("lock-only")
    await phone.tap("just-lock")
    await Self.finish(phone)
    #expect(phone.snapshot.situation == .justTheLock)
    #expect(phone.snapshot.plan?.lines.map(\.kind) == [.unlock, .lock])
    await Self.health(phone, "no")
    #expect(await phone.live(30).isEmpty)
    phone.page = .justTheLock
    phone.state = Setup.start(.justTheLock, phone.snapshot)
    await phone.tap("whole-plan")
    #expect(phone.snapshot.situation.isEmpty)
  }

  /// Into bed long before sleep, they may be lying awake.
  @Test func intoBedLongBeforeSleepBringsNoOffer() async {
    let phone = await Phone()
    phone.sleeps(.init(0, 40), .init(7))
    phone.page = .keepsUp
    await phone.choose("keeps", "cantStopThinking")
    await phone.tap("answered")
    #expect(phone.page == .intoBed)
    await phone.put(.step("bed", -1))
    await Self.finish(phone)
    #expect(phone.hours?.lock == TimeOfDay(23, 35))
    #expect(!phone.planner.questions(at: phone.now).contains(.lieAwake))
    await Self.health(phone, "no")
    #expect(await phone.live(60).allSatisfy { !$0.locksEarlier })
  }

  /// Closer than that it isn't known, so the plan asks, and offers nothing until it has.
  @Test func intoBedCloseToSleepThePlanStillAsks() async {
    let phone = await Phone()
    phone.sleeps(.init(0, 40), .init(7))
    phone.page = .keepsUp
    await phone.choose("keeps", "cantStopThinking")
    await phone.tap("answered")
    await Self.finish(phone)
    #expect(phone.planner.questions(at: phone.now).contains(.lieAwake))
    await Self.health(phone, "no")
    #expect(await phone.live(30).allSatisfy { !$0.locksEarlier })
  }

  @Test func noPageShowsThemWhenTheySleep() async {
    for often in ["often", "less", "unsure"] {
      let phone = await Phone()
      phone.sleeps(.init(0, 40), .init(7))
      phone.page = .keepsUp
      await phone.choose("keeps", "troubleSleeping")
      await phone.tap("answered")
      await phone.tap("often-\(often)")
      for page in Setup.pages {
        let says = Setup.page(page, phone.state, phone.snapshot).says
        #expect(!says.contains { $0.contains("12:40 am") }, "\(page.rawValue) after \(often)")
      }
      await Self.finish(phone)
      #expect(!phone.sent.contains { if case .plan(.usualTimes) = $0 { true } else { false } })
      #expect(phone.hours?.lock == TimeOfDay(0, 10))
    }
  }

  /// Nothing that says so reaches setup's own file.
  @Test func setupsOwnFileNeverSaysTheyHaveTrouble() async throws {
    let phone = await Self.shortSleeper([.losesTrack, .troubleSleeping], often: "often")
    let kept = try JSONEncoder().encode(try #require(phone.own[.setup]))
    let said = String(decoding: kept, as: UTF8.self)
    #expect(said.contains("losesTrack") && !said.contains("rouble") && !said.contains("often"))
  }
}
