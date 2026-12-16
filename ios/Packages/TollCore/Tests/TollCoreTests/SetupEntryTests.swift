import Foundation
import Testing

@testable import TollCore

/// D165: Dusk's button says Get started or Continue, and opens the deal for whoever must see it
/// before the free nights start, or setup for whoever has them running or has paid. Every row of
/// #298's table, the Keychain's unknown and unreadable copies (#140), and StoreKit not yet
/// answered.
struct SetupEntryTests {
  let now = date(2026, 12, 16, 12)
  let night = WeeklySchedule.everyDay(usual)
  let config = TollConfig.defaults
  let none = TrialStart(thisPhone: nil, appleID: nil)

  func entry(
    kept: [SetupDraft.Step] = [], start: TrialStart? = nil, trial: TrialState = TrialState()
  ) -> SetupEntry {
    SetupEntry(
      kept: kept, start: start ?? none, trial: trial, now: now, sleep: night, calendar: london,
      config: config)
  }

  func started(daysAgo days: Int) -> Date { now.addingTimeInterval(-Double(days) * 86_400) }

  func phone(_ start: Date) -> TrialStart { TrialStart(thisPhone: start, appleID: nil) }

  /// Started Nov 1 at noon, the 7th night ends Nov 8 at 7 am.
  let usedStart = date(2026, 11, 1, 12)
  let usedEnd = date(2026, 11, 8, 7)

  func legacy() -> TrialState {
    var trial = TrialState()
    trial.purchased = true
    return trial
  }

  func monthly(_ status: Subscription.Status, until: Date, renews: Bool = true) -> TrialState {
    var trial = TrialState()
    trial.subscription = Subscription(status: status, until: until, renews: renews)
    return trial
  }

  @Test func someoneNewGetsStartedAndSeesTheDeal() {
    let first = entry()
    #expect(!first.returning)
    #expect(first.button == "Get started")
    #expect(first.next == .deal(.fresh))
  }

  @Test func keptProgressContinuesToItsStep() {
    let kept: [SetupDraft.Step] = [.fit, .sleep, .around, .screenTime]
    let resumed = entry(kept: kept)
    #expect(resumed.button == "Continue")
    #expect(resumed.next == .steps(kept))
    // Whatever else is true: the deal was passed before the progress was made.
    #expect(entry(kept: kept, start: phone(usedStart)).next == .steps(kept))
    #expect(entry(kept: kept, trial: legacy()).next == .steps(kept))
  }

  @Test func freeNightsRunningSkipTheDeal() {
    let running = entry(start: phone(started(daysAgo: 3)))
    #expect(running.button == "Continue")
    #expect(running.next == .steps([.fit]))
    // Begun on another phone on the same Apple ID (D78).
    let iCloud = TrialStart(thisPhone: nil, appleID: started(daysAgo: 2))
    #expect(entry(start: iCloud).next == .steps([.fit]))
    #expect(entry(start: iCloud).returning)
  }

  @Test func freeNightsUsedAndNothingBoughtSeeTheDealSayingSo() {
    let used = entry(start: phone(usedStart))
    #expect(used.button == "Continue")
    #expect(used.next == .deal(.used(endedAt: usedEnd)))
    // The earliest start wins, the state's or the Keychain's (D78).
    var trial = TrialState()
    trial.start = usedStart
    #expect(
      entry(start: phone(started(daysAgo: 1)), trial: trial).next == .deal(.used(endedAt: usedEnd)))
    // Found over before and kept (D141): that moment is the one said.
    trial.ended = date(2026, 11, 9, 7)
    #expect(entry(trial: trial).next == .deal(.used(endedAt: date(2026, 11, 9, 7))))
  }

  @Test func legacyEditionOrAnActiveMonthlySkipTheDeal() {
    for trial in [
      legacy(),
      monthly(.active, until: date(2027, 1, 15, 9)),
      monthly(.billingGrace, until: date(2026, 12, 20, 9)),
      // Cancelled but paid to its date.
      monthly(.active, until: date(2026, 12, 30, 9), renews: false),
    ] {
      let paid = entry(start: phone(usedStart), trial: trial)
      #expect(paid.button == "Continue")
      #expect(paid.next == .steps([.fit]))
      #expect(entry(trial: trial).next == .steps([.fit]))
    }
  }

  @Test func aMonthlyThatEndedSeesTheDealAndContinues() {
    let ended = monthly(.expired, until: date(2026, 12, 1, 9), renews: false)
    #expect(entry(trial: ended).returning)
    #expect(entry(trial: ended).next == .deal(.fresh))
    #expect(entry(start: phone(usedStart), trial: ended).next == .deal(.used(endedAt: usedEnd)))
    // Apple stopped access while it retries: Monthly is still the person's, so the choice offers
    // Legacy Edition with the warning that Monthly keeps renewing (D163).
    let retry = monthly(.billingRetry, until: date(2026, 12, 10, 9))
    #expect(entry(start: phone(usedStart), trial: retry).next == .deal(.used(endedAt: usedEnd)))
    #expect(PurchaseChoice(trial: retry, prices: StorePrices()).warns)
    // Past its date with no word for longer than the grace: not paid for now.
    let unchecked = monthly(.active, until: date(2026, 12, 1, 9))
    #expect(entry(start: phone(usedStart), trial: unchecked).next == .deal(.used(endedAt: usedEnd)))
  }

  /// #140: the Keychain didn't answer, or holds a copy this build can't read.
  @Test func unknownAndUnreadableKeychainCopies() {
    // Neither answered: nothing on record for the words, and Done writes nothing over them.
    let unknown = TrialStart(thisPhone: .unknown, appleID: .unknown)
    #expect(entry(start: unknown).next == .deal(.fresh))
    #expect(!entry(start: unknown).returning)
    #expect(unknown.begun(now: now) == unknown)
    // One unknown: the other decides.
    let other = TrialStart(thisPhone: .unknown, appleID: .date(usedStart))
    #expect(entry(start: other).next == .deal(.used(endedAt: usedEnd)))
    let running = TrialStart(thisPhone: .date(started(daysAgo: 3)), appleID: .unknown)
    #expect(entry(start: running).next == .steps([.fit]))
    // Unreadable: a start no later than it was written, never new free nights.
    let old = TrialStart(
      thisPhone: .unreadable(writtenAt: usedStart), appleID: TrialStart.Reading.none)
    #expect(entry(start: old).returning)
    #expect(entry(start: old).next == .deal(.used(endedAt: usedEnd)))
    let recent = TrialStart(
      thisPhone: TrialStart.Reading.none, appleID: .unreadable(writtenAt: started(daysAgo: 2)))
    #expect(entry(start: recent).next == .steps([.fit]))
  }

  /// Before StoreKit answers on a new install, nothing is bought: the deal shows, with Restore.
  /// Its answer, once in, decides; with no answer, a copy kept from before still counts (D163).
  @Test func storeKitNotYetAnswered() {
    #expect(entry().next == .deal(.fresh))
    var trial = TrialState()
    StoreReading.apply(
      StoreReading(entitlements: [.init(product: StoreProduct.legacy.rawValue)], monthly: .none),
      to: &trial, now: now, config: config)
    #expect(entry(trial: trial).button == "Continue")
    #expect(entry(trial: trial).next == .steps([.fit]))

    var kept = monthly(.active, until: date(2027, 1, 15, 9))
    StoreReading.apply(StoreReading(monthly: .unknown), to: &kept, now: now, config: config)
    #expect(entry(start: phone(usedStart), trial: kept).next == .steps([.fit]))
  }

  /// Ask to Buy's line over the deal says what the deal said of the free nights.
  @Test func askToBuyOverTheDeal() {
    #expect(
      Copy.Purchase.pending(deal: .fresh, entitled: true)
        == "Your free nights work until someone in your family approves it.")
    #expect(
      Copy.Purchase.pending(deal: .used(endedAt: usedEnd), entitled: true)
        == "Dusk turns on once someone in your family approves it.")
    #expect(
      Copy.Purchase.pending(deal: nil, entitled: true)
        == "Your free nights continue until someone in your family approves it.")
    #expect(
      Copy.Purchase.pending(deal: nil, entitled: false)
        == "Dusk turns back on once someone in your family approves it.")
  }

  /// The deal's words: Dusk is paid, the nights' length, what stops and that nothing is charged
  /// (Apple's rule for a free trial), one short sentence a line (D152), no exclamation marks.
  @Test func theDealsWords() {
    #expect(Copy.Deal.title == "Dusk is paid")
    #expect(Copy.Deal.free(nights: 7) == "Your first 7 nights are free.")
    #expect(
      Copy.Deal.whenTheyEnd
        == "When they end, nothing is charged and Dusk turns off until you choose.")
    #expect(Copy.Deal.used("Nov 8") == "Your free nights ended Nov 8.")
    #expect(Copy.Fit.start(nights: 7) == "Start my 7 free nights")
    for line in [
      Copy.Deal.free(nights: 7), Copy.Deal.whenTheyEnd, Copy.Deal.used("Nov 8"),
      Copy.Deal.usedLine,
    ] {
      #expect(RareLine.isShort(line), "\(line)")
      #expect(!line.contains("!"), "\(line)")
    }
    for words in [Copy.Deal.title, Copy.Deal.buyNow, Copy.Setup.getStarted] {
      #expect(!words.contains("!"))
    }
  }
}
