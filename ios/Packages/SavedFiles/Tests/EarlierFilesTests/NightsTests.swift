import Foundation
import Promises
import Testing

@testable import EarlierFiles

struct NightsTests {
  typealias S = Samples

  @Test func everyNightComesOverOnce() throws {
    let log = try S.data("past", "jsonl")
    let nights = EarlierNights.read(log: log)
    #expect(nights.map(\.night.day) == Array(10...17))
    #expect(nights.allSatisfy { $0.locked && $0.start == .onTime && $0.end == .onTime })
    #expect(nights[1].unlocks == 1 && nights[6].unlocks == 1)
    // The last one locked 60 minutes before sleep, and that was its plan.
    #expect(nights[7].planned == Span(lock: S.date(17, 21, 30), unlock: S.date(18, 7, 15)))
  }

  /// The log holds sleep from Apple Health, and none of it comes along.
  @Test func nothingFromHealthComesOver() throws {
    let nights = EarlierNights.read(log: try S.data("past", "jsonl"))
    let text = String(decoding: try JSONEncoder().encode(nights), as: UTF8.self)
    let asleep = S.date(12, 23, 20).timeIntervalSinceReferenceDate
    #expect(!text.contains("\(Int(asleep))") && !text.contains("440"))
  }

  @Test func aBadLineCostsOnlyItself() throws {
    let log = try S.data("past", "jsonl")
    let cut = Data(log.dropLast(40)) + Data("\nnot a line\n{\"night\":7}\n".utf8)
    #expect(EarlierNights.read(log: cut).count == 7)
    #expect(EarlierNights.read(log: Data()).isEmpty)
  }

  @Test func nightsThatDidntLockSayWhy() {
    func night(_ lock: String, _ more: String = "") -> NightRecord? {
      EarlierNights.read(log: Data("{\"night\":\"2026-11-10\"\(more),\"dusk\":{\(lock)}}".utf8))
        .first
    }
    #expect(night("\"ran\":false,\"paused\":true")?.whyNotDue == .paused)
    #expect(night("\"ran\":false", ",\"away_all_night\":true")?.whyNotDue == .notAtHome)
    #expect(night("\"ran\":false,\"outcome\":\"missed\"")?.start == .never)
    #expect(night("\"ran\":false")?.start == .cantTell)
  }

  @Test func aLateNightStaysLate() {
    let line = """
      {"night":"2026-11-10","planned_bedtime":"2026-11-10T22:30:00Z",\
      "planned_wake":"2026-11-11T07:00:00Z","gap_min":15,"block_start":"2026-11-10T23:00:00Z",\
      "block_end":"2026-11-11T07:00:00Z","dusk":{"ran":true,"outcome":"late"}}
      """
    #expect(EarlierNights.read(log: Data(line.utf8)).first?.start == .late(minutes: 45))
  }

  @Test func theCopyOfAYearIsReadWholeOrNotAtAll() throws {
    let text = """
      dusk-nights 1 2026
      1109 0 - - - - - - - 1
      1110 1 630 1140 510 0 2 700 .
      1111 1 615 1140 525 1 0 - 640,650 0 new

      """
    let nights = try #require(EarlierNights.read(year: text, in: S.calendar))
    #expect(nights.map(\.locked) == [false, true, true])
    #expect(nights[0].whyNotDue == .paused)
    #expect(nights[1].planned == Span(lock: S.date(10, 22, 30), unlock: S.date(11, 7)))
    #expect(nights[2].unlocks == 1)
    #expect(EarlierNights.read(year: text + "11", in: S.calendar) == nil)
    #expect(EarlierNights.read(year: "dusk-nights 2 2026\n", in: S.calendar) == nil)

    let log = EarlierNights.read(log: try S.data("past", "jsonl"))
    let all = EarlierNights.merged(log, nights)
    #expect(all.map(\.night.day) == Array(9...17))
    #expect(all[1] == log[0])
  }

  @Test func theLastNightGivesTheTimesBack() throws {
    let log = try S.data("past", "jsonl")
    let usual = EarlierNights.usual(from: log, in: S.calendar)
    #expect(usual?.byWeekday[1] == .init(lock: TimeOfDay(21, 30), unlock: TimeOfDay(7, 15)))
    #expect(EarlierNights.usual(from: Data(), in: S.calendar) == nil)
  }
}
