import Foundation
import SleepModel
import Testing

@testable import TollCore

/// How the person says they slept (D65, D128): one optional answer a night, kept as a correction
/// to the night's record, asked on last night's card and drawn on Your sleep from their own answers.
struct SleepRatingTests {
  let fit = FitFlowTests()
  let mornings = MorningSleepTests()
  let trendTests = SleepTrendsTests()

  @Test func anAnswerArrivesAsACorrection() throws {
    let log = fit.files()
    #expect(log.record([try fit.monday()], calendar: london, model: stamp) == 1)
    let night = date(2026, 11, 16, 0)
    #expect(log.rate(night, 4, calendar: london))
    #expect(log.lines().count == 2)
    #expect(log.past(calendar: london).map(\.rating) == [4])
    // The record is still one the model reads, at the next revision.
    let record = try JSONDecoder().decode(NightRecord.self, from: try #require(log.current().first))
    #expect(record.rev == 2)
  }

  @Test func aChangedAnswerIsOneMoreLineAndTheSameAnswerIsNone() {
    let log = fit.files()
    log.record([try! fit.monday()], calendar: london, model: stamp)
    let night = date(2026, 11, 16, 0)
    #expect(log.rate(night, 4, calendar: london))
    #expect(log.rate(night, 4, calendar: london))
    #expect(log.lines().count == 2)
    #expect(log.rate(night, 2, calendar: london))
    #expect(log.lines().count == 3)
    #expect(log.past(calendar: london).map(\.rating) == [2])
  }

  @Test func onlyARecordedNightAndARealLevelCanBeAnswered() {
    let log = fit.files()
    #expect(!log.rate(date(2026, 11, 16, 0), 3, calendar: london))
    log.record([try! fit.monday()], calendar: london, model: stamp)
    #expect(!log.rate(date(2026, 11, 16, 0), 0, calendar: london))
    #expect(!log.rate(date(2026, 11, 16, 0), 6, calendar: london))
    #expect(log.lines().count == 1)
  }

  @Test func healthsSleepAndTheAnswerKeepEachOther() throws {
    let log = fit.files()
    log.record([try fit.monday()], calendar: london, model: stamp)
    let night = date(2026, 11, 16, 0)
    #expect(log.rate(night, 5, calendar: london))
    let slept = SleepNight(
      night: night, onset: date(2026, 11, 16, 23, 5), wake: date(2026, 11, 17, 6, 50),
      asleepMinutes: 440, awakeMinutes: 15, source: .watch)
    #expect(log.correct(with: [slept], calendar: london) == 1)
    #expect(log.rate(night, 3, calendar: london))
    let past = try #require(log.past(calendar: london).first)
    #expect(past.rating == 3)
    #expect(past.slept?.minutes == 440)
  }

  @Test func theCardAsksOnceTheNightHasARecord() throws {
    let state = mornings.state(health: false)
    #expect(try mornings.morning(state).rating == nil)
    var record = mornings.slept
    record.slept = nil
    let asked = try #require(try mornings.morning(state, history: [record]).rating)
    #expect(asked.levels == 5)
    #expect(asked.chosen == nil)
    #expect(asked.spoken == "How did you sleep?")
    record.rating = 4
    let answered = try #require(try mornings.morning(state, history: [record]).rating)
    #expect(answered.chosen == 4)
    #expect(answered.spoken == "How did you sleep? Well")
  }

  @Test func yourSleepDrawsTheAnswersAndLeadsWithThemWithoutHealth() throws {
    var nights = (24...30).map { trendTests.night($0, reach: 20) }
    #expect(trendTests.measure(trendTests.trends(nights, health: false), .rating) == nil)
    for (index, rating) in [3, 4, 4, 5].enumerated() { nights[index + 3].rating = rating }
    let trends = trendTests.trends(nights, health: false)
    let measure = try #require(trendTests.measure(trends, .rating))
    #expect(trends.measures.first?.kind == .rating)
    #expect(measure.value == "4")
    #expect(measure.detail == "Out of 5, your answers on the last 4 nights")
    #expect(measure.chart.style == .bars)
    #expect(measure.change == nil)
    #expect(!measure.standIn)
  }

  @Test func twoAnswersAreTooFewToShow() {
    var nights = (24...30).map { trendTests.night($0, reach: 20) }
    nights[5].rating = 2
    nights[6].rating = 5
    #expect(trendTests.measure(trendTests.trends(nights, health: false), .rating) == nil)
  }

  @Test func theWordsNameEveryLevel() {
    #expect((1...5).map { Copy.Rating.name($0, of: 5) }.first == Copy.Rating.low)
    #expect(Copy.Rating.name(5, of: 5) == Copy.Rating.high)
    #expect(Copy.Rating.spoken(3, of: 5) == "OK, 3 of 5")
  }
}
