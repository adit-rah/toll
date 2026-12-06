import Foundation
import Testing

@testable import TollCore

/// Last night against the person's own usual night (D130): read from Health's sleep, with nothing
/// to answer, only once they have nights enough of their own.
struct NightReadTests {
  /// A night in November asleep `onset` minutes after 11 pm for `asleep` minutes.
  func night(_ day: Int, onset: Int = 0, asleep: Int = 450) -> PastNight {
    let eleven = date(2026, 11, day, 23)
    let start = eleven.addingTimeInterval(Double(onset) * 60)
    return PastNight(
      night: date(2026, 11, day, 0), ran: true,
      slept: .init(
        onset: start, wake: start.addingTimeInterval(Double(asleep) * 60), minutes: asleep))
  }

  /// Six usual nights, asleep at 11 pm for 7 h 30 m, then the 16th.
  func read(_ last: PastNight, usual: Int = 6) -> NightRead? {
    let history = (16 - usual..<16).map { night($0) } + [last]
    return NightRead(night: date(2026, 11, 16, 0), history: history, calendar: london)
  }

  @Test func aNightNearUsualSaysSo() throws {
    let usual = try #require(read(night(16, onset: 10, asleep: 440)))
    #expect(usual.way == .steady)
    #expect(usual.title == "About your usual night")
    #expect(usual.detail == "Sleep, falling asleep and waking were all near your usual")
  }

  @Test func moreSleepAndEarlierIsBetter() throws {
    // Asleep 35 min earlier and waking at the usual time: 35 min more sleep.
    let better = try #require(read(night(16, onset: -35, asleep: 485)))
    #expect(better.way == .toward)
    #expect(better.title == "Better than your usual night")
    #expect(better.detail == "35 min more sleep · asleep 35 min earlier")
    #expect(
      better.spoken == "Better than your usual night. 35 min more sleep · asleep 35 min earlier.")
  }

  @Test func lessSleepLaterAndAWakeFarFromUsualIsBelow() throws {
    let below = try #require(read(night(16, onset: 60, asleep: 330)))
    #expect(below.way == .away)
    #expect(below.title == "Below your usual night")
    #expect(below.detail == "2 h less sleep · asleep 60 min later · woke 60 min earlier")
  }

  @Test func factorsThatCancelReadAsUsualAndStillSayWhy() throws {
    // Asleep earlier, but up well before the usual time.
    let mixed = try #require(read(night(16, onset: -30, asleep: 435)))
    #expect(mixed.way == .steady)
    #expect(mixed.title == "About your usual night")
    #expect(mixed.detail == "Asleep 30 min earlier · woke 45 min earlier")
  }

  @Test func nothingIsSaidWithoutNightsEnoughOrWithoutSleep() {
    #expect(read(night(16), usual: 4) == nil)
    #expect(read(night(16), usual: 5) != nil)
    var none = night(16)
    none.slept = nil
    #expect(read(none) == nil)
  }

  /// Your sleep's charts start at the first night they have, so a first week fills the card.
  @Test func aChartStartsAtItsFirstNight() throws {
    let trends = SleepTrends(
      nights: (25...30).map { night($0) }, health: true, now: date(2026, 12, 1, 9),
      calendar: london)
    let asleep = try #require(trends.measures.first { $0.kind == .timeAsleep })
    #expect(asleep.chart.values.count == 6)
    #expect(asleep.chart.values.allSatisfy { $0 != nil })
    #expect(asleep.chart.recentColumns == 6)
  }

  /// A measure opened (D130) says which nights its chart spans and how far they ranged.
  @Test func anOpenedMeasureSaysItsNightsAndItsRange() throws {
    let nights = (25...30).map { night($0, asleep: $0 == 25 ? 520 : 480) }
    let trends = SleepTrends(
      nights: nights, health: true, now: date(2026, 12, 1, 9), calendar: london)
    let asleep = try #require(trends.measures.first { $0.kind == .timeAsleep })
    #expect(asleep.span == "Wed, 25 Nov – Mon, 30 Nov")
    #expect(asleep.range == "Between 8 h and 8 h 40 m")
    #expect(!asleep.about.isEmpty)
  }
}
