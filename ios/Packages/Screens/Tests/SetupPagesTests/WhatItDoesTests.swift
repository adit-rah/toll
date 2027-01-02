import Foundation
import Pages
import Promises
import Testing
import Words

@testable import SetupPages

/// "What should it do for you?": each offer is one tap, iPhone's question, and "On".
@Suite struct WhatItDoesTests {
  static func atTheOffers(
    _ ticks: [KeptUpBy] = [], typed: Bool = false, weekendLater: Int = 0
  ) async -> Phone {
    let phone = await Phone()
    if !typed { phone.sleeps(.init(23, 40), .init(7), weekendLater: weekendLater) }
    await phone.tap("begin")
    for tick in ticks { await phone.choose("keeps", tick.rawValue) }
    await phone.tap("answered")
    for _ in 0..<6 where phone.page != .whichApps {
      switch phone.page {
      case .howOften: await phone.tap("often-less")
      case .askTimes: await phone.tap("type")
      case .foundTimes: await phone.tap("use-found")
      default: await phone.tap(phone.drawn.main?.id ?? "")
      }
    }
    await phone.tap("choose")
    return phone
  }

  private func row(_ offer: Offer, _ phone: Phone) -> Row? {
    phone.rows.first { $0.id == offer.rawValue }
  }

  @Test func eachSaysWhatItSavesWithItsRealTime() async {
    let phone = await Self.atTheOffers([.losesTrack], typed: true)
    #expect(phone.page == .offers)
    #expect(
      phone.drawn.says == [
        "What should \(AppName.current) do for you?", "All of these are optional.", "Continue",
        "Remind me before apps lock", "At 10:50 pm, 10 minutes before the lock",
        "Wake me up", "With an alarm at 7:00 am",
        "Plan for early mornings", "Uses start times in your calendar",
        "Show how long I slept", "Each morning, from Apple Health",
      ])
    #expect(phone.rows.allSatisfy { $0.end == .button("Turn on".phrase) })
  }

  @Test func nightsThatDifferAreSaidAsTheyAre() async {
    let phone = await Self.atTheOffers(weekendLater: 60)
    let says = phone.drawn.says
    #expect(says.contains("10 minutes before the lock"))
    #expect(says.contains("With an alarm at 7:00 am, 8:00 am on weekends"))
  }

  @Test(arguments: Offer.allCases)
  func aTapAsksAndThenItIsOn(_ offer: Offer) async {
    let phone = await Self.atTheOffers(typed: true)
    let before = phone.rows.map(\.id)
    await phone.tap(offer.rawValue)
    #expect(phone.asked.last == offer.question && phone.page == .offers)
    #expect(row(offer, phone)?.end == .done("On".phrase))
    // Nothing else moved, and a second tap asks nothing.
    #expect(phone.rows.map(\.id) == before)
    let asked = phone.asked.count
    await phone.tap(offer.rawValue)
    #expect(phone.asked.count == asked)
    if let line = offer.line {
      #expect(phone.snapshot.plan?.line(line) != nil)
      await phone.tap("offered")
      #expect(phone.rows.first { $0.id == line.rawValue }?.end == .toggle(true))
    }
  }

  @Test(arguments: [Offer.reminder, .alarm, .earlyMornings])
  func aNoSaysHowToTurnItOnAndAsksNothingMore(_ offer: Offer) async {
    let phone = await Self.atTheOffers()
    phone.says[offer.question] = false
    await phone.tap(offer.rawValue)
    #expect(row(offer, phone)?.detail?.text == "You can allow it in Settings")
    await phone.tap(offer.rawValue)
    #expect(phone.asked.last == .systemSettings)
    // Allowed there, it's one tap and no question.
    phone.allowed[offer.question] = true
    if offer.line != nil { #expect(row(offer, phone)?.end == .button("Turn on".phrase)) }
    await phone.tap(offer.rawValue)
    #expect(row(offer, phone)?.end == .done("On".phrase))
    #expect(phone.asked.last == .systemSettings)
  }

  @Test func continueAlwaysWorksAndPromisesNoReminderIPhoneWontShow() async {
    let phone = await Self.atTheOffers([.losesTrack])
    await phone.tap("offered")
    #expect(phone.page == .firstPlan && phone.asked == [.screenTime, .chooseApps])
    #expect(phone.rows.first { $0.id == "reminder" }?.end == .toggle(false))
    // Its switch is the same offer again.
    await phone.put(.toggle("reminder", true))
    #expect(phone.asked.last == .notifications)
    #expect(phone.rows.first { $0.id == "reminder" }?.end == .toggle(true))
    await phone.tap("start")
    #expect(phone.asked.filter { $0 == .notifications }.count == 1 && phone.page == .tonight)
  }

  @Test func aReminderRefusedAtItsSwitchStaysOff() async {
    let phone = await Self.atTheOffers([.losesTrack])
    await phone.tap("offered")
    phone.says[.notifications] = false
    await phone.put(.toggle("reminder", true))
    #expect(phone.page == .firstPlan && phone.snapshot.plan?.line(.reminder) == nil)
    #expect(!phone.rows.contains { $0.id == "reminder" })
  }

  /// Nothing about sleep for whoever leaves theirs alone, or has no one time to wake up at.
  @Test func onlyWhatTheirAnswersAllow() async {
    let trouble = await Self.atTheOffers([.troubleSleeping])
    #expect(trouble.page == .offers && trouble.rows.map(\.id) == ["reminder"])
    let changes = await Self.atTheOffers([.scheduleChanges])
    #expect(changes.rows.map(\.id) == ["reminder", "lastNight"])
    let found = await Phone()
    found.sleeps(.init(23, 40), .init(7))
    found.allowed[.health] = true
    found.page = .whichApps
    await found.tap("choose")
    #expect(found.rows.map(\.id) == ["reminder", "alarm", "earlyMornings"])
  }

  /// Just the lock, without apps or with a reminder refused before: there's nothing to offer.
  @Test func withNothingToOfferThePageIsLeftOut() async {
    let phone = await Self.atTheOffers([.troubleSleeping])
    phone.allowed[.notifications] = false
    phone.page = .whichApps
    await phone.tap("keep-apps")
    #expect(phone.page == .firstPlan)
    #expect(Setup.unfinished(phone.snapshot) == Setup.landings.filter { $0 != .offers })
  }

  /// Left here with everything allowed meanwhile, they come back to the plan.
  @Test func comingBackToNothingLeftToOfferIsThePlan() async {
    let phone = await Self.atTheOffers([.troubleSleeping])
    #expect(Setup.unfinished(phone.snapshot).last == .offers)
    phone.allowed[.notifications] = false
    #expect(Setup.unfinished(phone.snapshot).last == .firstPlan)
  }

  @Test func anAlarmIPhoneDidNotSetIsNeverOn() async {
    let phone = await Self.atTheOffers()
    await phone.tap("alarm")
    var now = phone.snapshot
    now.facts[.alarmsHeld] = Fact(
      AlarmsHeld(rings: [], trouble: .notSet), source: .told, asOf: now.now)
    let page = Setup.page(.offers, phone.state, now)
    #expect(
      page.says.contains("iPhone didn’t set this one.") && page.says.contains("Turn on") == false)
    guard case .rows(let rows)? = page.parts.first else { return }
    #expect(rows.first { $0.id == "alarm" }?.end == .button("Turn on".phrase))
  }

  /// The plan answers what they ticked.
  @Test func linesSayWhichAnswerTheyComeFrom() async {
    let phone = await Self.atTheOffers([.losesTrack, .onlyFreeTime, .cantStopThinking])
    await phone.tap("reminder")
    await phone.tap("alarm")
    await phone.tap("offered")
    let says = Dictionary(uniqueKeysWithValues: phone.rows.map { ($0.id, $0.detail?.text) })
    #expect(says["reminder"] == "Because you lose track of time")
    #expect(says["freeTime"] == "Because it’s your only free time")
    #expect(says["tomorrowsTasks"] == "Because you can’t stop thinking")
    #expect(says["alarm"] == "You turned it on")
    #expect(
      phone.drawn.says.contains("From 30 minutes before you get into bed until you wake up."))
  }

  /// Health's answer is shown before anything is counted from it.
  @Test func whoTapsHealthSeesWhatItFoundAlsoIfTheyThink() async {
    let phone = await Phone()
    await phone.tap("begin")
    await phone.choose("keeps", "cantStopThinking")
    await phone.tap("answered")
    #expect(phone.page == .askTimes && phone.drawn.main?.id == "health")
    phone.waitsFor = [.health]
    await phone.tap("health")
    phone.sleeps(.init(23, 40), .init(7))
    await phone.answer(.health, true)
    #expect(phone.page == .foundTimes)
    await phone.tap("use-found")
    #expect(phone.page == .intoBed)
  }

  @Test func whoSetsUpAgainIsOfferedNothingAndHasFourSteps() async {
    let phone = await AgainTests.phone()
    await phone.tap("begin")
    #expect(phone.drawn.step?.text == "1 of 4")
    for _ in 0..<8 where phone.page != .firstPlan {
      #expect(phone.page != .offers)
      await phone.tap(phone.page == .whichApps ? "keep-apps" : phone.drawn.main?.id ?? "")
    }
    #expect(phone.drawn.step?.text == "4 of 4" && phone.drawn.evening == 1)
  }
}
