import Foundation
import Messages
import Promises
import Testing
import WidgetRules
import Words

@testable import Start

/// The phone lands under another clock than the one its files were saved by. Before the app is opened
/// there a widget says no time of the old one, and from then on it and Tonight say the lock's own.
@MainActor @Suite(.serialized) struct FlownBreakerTests {
  private static let sizes: [WidgetSize] = [.small, .wide, .large, .lockRectangle, .lockCircle]

  private func found<Value: Decodable>(_ path: String, _ someone: Someone) -> Value? {
    let name = (path as NSString).lastPathComponent
    let data =
      someone.iPhone.state.withLock { $0.files[name] }
      ?? (try? Data(contentsOf: someone.iPhone.folder.appending(path: name)))
    return data.flatMap { LeftFile.value(Value.self, in: $0) }
  }

  private func cards(_ someone: Someone) -> [WidgetCard] {
    let calendar = someone.iPhone.calendar
    let day: WidgetDay? = found(WidgetDay.file, someone)
    let answer: WidgetAnswer? = found(WidgetAnswer.file, someone)
    return Self.sizes.map { size in
      let messages = Messenger(
        appName: "App", plan: DayPlan(day, calendar: calendar, size: size), history: History(),
        calendar: { calendar })
      return WidgetRule.card(
        at: someone.now, in: calendar, WidgetInputs(answer: answer, day: day), messages, size: size)
    }
  }

  @Test(
    arguments: zip(
      ["Europe/Istanbul", "America/Los_Angeles", "Pacific/Auckland", "Asia/Kolkata"],
      [(12, 5), (19, 0), (2, 0), (22, 40)]))
  func theTimesAreTheClocksThere(zone: String, at time: (Int, Int)) async throws {
    for isStartedAnew in [false, true] {
      let life = await OfferLife.evening([])
      let someone = life.someone
      someone.wait(till: 12, 0)
      await someone.front()
      someone.wait(till: time.0, time.1)
      await someone.front()
      await someone.host.settled()
      let usual = try #require(someone.host.snapshot().usual)
      #expect(cards(someone).contains { !$0.said.isEmpty }, "it says something at home")

      someone.iPhone.set { $0.zone = zone }
      for card in cards(someone) {
        #expect(card.said.isEmpty && !card.padlock && card.span == nil, "\(card.said)")
        #expect(card.circle == nil || card.circle == .unknown)
      }

      if isStartedAnew { await someone.launch() } else { await someone.front() }
      await someone.host.settled()
      let now = someone.host.snapshot()
      let calendar = someone.iPhone.calendar
      #expect(now.calendar.timeZone.identifier == zone)
      let span = try #require(now.lock.span, "\(now.lock.state)")
      let clock = { Format.time($0, in: calendar).replacingOccurrences(of: "\u{a0}", with: " ") }
      let said = "\(zone) \(time) \(now.lock.state) \(clock(span.lock)) to \(clock(span.unlock))"
      // A lock that's on was agreed to for its own hours. The next one goes by the clock there.
      if !now.lock.isNight {
        let night = Night(containing: span.lock, in: calendar)
        let hours = try #require(usual.byWeekday[night.weekday(in: calendar)])
        #expect(
          clock(span.lock) == clock(night.date(at: hours.lock, in: calendar) ?? .now), "\(said)")
        #expect(clock(span.unlock) == Format.plain(Format.time(hours.unlock)), "\(said)")
      }
      someone.open(.tonight)
      let page = try #require(someone.page).shown.joined(separator: " | ")
      let times = [clock(span.lock), clock(span.unlock)]
      #expect(times.contains(where: page.contains), "\(said): \(page)")
      for card in cards(someone) {
        #expect(card.span == nil || card.span == span, "\(said): \(card.said)")
        let words = card.said.replacingOccurrences(of: "\u{a0}", with: " ")
        if words.contains("lock") {
          #expect(times.contains(where: words.contains), "\(said): \(words)")
        }
      }
      #expect(cards(someone).contains { $0.span == span }, "\(said)")
    }
  }
}

extension WidgetCard {
  /// All its words, as they're read.
  fileprivate var said: String { [lead, big, note].compactMap { $0 }.joined(separator: " ") }
}
