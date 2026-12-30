import Foundation
import Pages
import Promises
import StandIns
import Testing
import Words

@testable import SetupPages

/// Twelve people go through setup by every way there is to give a time, at hours around their lock
/// time. Every lock time a page names on the way is held to when apps are then really shut: tonight
/// and the seven nights after it.
@Suite struct HeldTests {
  @Test(arguments: People.all, Walker.Way.allCases)
  func appsAreShutWhenThePagesSaid(_ person: Person, _ way: Walker.Way) async throws {
    let who = People.all.firstIndex { $0.id == person.id } ?? 0
    let turn = who + (Walker.Way.allCases.firstIndex(of: way) ?? 0)
    // A push stands before "Start" at one of the times below for each person and way, which still is
    // every time for every way. The nightly run takes three each.
    let isQuick = ProcessInfo.processInfo.environment["PROOF_QUICK"] == "1"
    // Everyone walks at another hour of a Wednesday, and stands there from the Thursday to the Sunday,
    // so both edges of the weekend are in it.
    let before = await Phone(person.timeZone, day: 6, turn * 5 % 24, 10)
    let named = await Walker(person, way).walk(before)
    #expect(!named.isEmpty)
    let lock = person.asleep.adding(-30)
    let times = [
      lock.adding(-180), lock.adding(-1), lock, lock.adding(1), lock.adding(90),
      person.awake.adding(-60), person.awake.adding(-1), person.awake, person.awake.adding(180),
    ]
    for (place, time) in times.enumerated() where (place + turn) % (isQuick ? 9 : 3) == 0 {
      let day = 7 + (place + who) % 4
      for button in ["tomorrow", "lock-now"] {
        let phone = Phone(copying: before)
        phone.go(day, time.hour, time.minute)
        // Once here, and not again for each question about it.
        phone.lock.iPhone.live(to: phone.now)
        let at = "\(way.rawValue), the \(day)th at \(Format.time(time)), \(button)"
        // Where there was one way to start, the second try would be the same.
        if try await !start(phone, named, button, Comment(rawValue: at)) { break }
      }
    }
  }

  /// Presses "Start" and compares. True when "Lock now" was offered too.
  private func start(_ phone: Phone, _ named: [Clock.Named], _ button: String, _ at: Comment)
    async throws -> Bool
  {
    try #require(phone.page == .firstPlan, at)
    let plan = phone.drawn
    let promised = Clock.nights(plan)
    try #require(promised.count == 7, "\(plan.says) \(at)")
    // Checked all at once: a check for each evening of each sentence took most of the test's time.
    let broken = named.filter { said in
      said.evenings.contains {
        promised[$0]?.lock != said.lock
          || (said.unlock ?? promised[$0]?.unlock) != promised[$0]?.unlock
      }
    }
    #expect(broken.isEmpty, "\(broken.map { "\($0.page): \($0.words)" }) \(at)")
    // Nobody has agreed to anything yet.
    let end = phone.now + 8 * 86_400
    #expect(phone.lock.shut(until: end).isEmpty, at)

    let spans = Self.spans(promised, phone)
    let on = spans.first { $0.lock < phone.now && $0.contains(phone.now) }
    var held = spans.filter { $0.lock >= phone.now }
    let next = try #require(held.first, at)
    await phone.tap("start")
    #expect((phone.page == .pastLock) == (on != nil), at)
    var canLockNow = false
    if let on {
      #expect(!phone.snapshot.lock.isLocked, at)
      let page = phone.drawn
      let past = "It’s past \(phone.time(on.lock)), your lock time."
      #expect(page.says.contains(past), "\(page.says) \(at)")
      let start = try #require(page.label("tomorrow"), at)
      #expect(start.hasSuffix(" \(phone.time(next.lock))"), "\(start) \(at)")
      canLockNow = page.label("lock-now") != nil
      if canLockNow, button == "lock-now" {
        #expect(page.label(button) == "Lock now until \(phone.time(on.unlock))", at)
        held.insert(Span(lock: phone.now, unlock: on.unlock), at: 0)
        await phone.tap(button)
      } else {
        await phone.tap("tomorrow")
      }
    }
    let shut = phone.lock.shut(until: end)
    let wanted = held.filter { $0.lock < end }
      .map { Span(lock: $0.lock, unlock: min($0.unlock, end)) }
    #expect(shut == wanted, at)
    #expect(phone.lock.refused.isEmpty, at)
    if !phone.snapshot.lock.isLocked {
      phone.page = .widgetSteps
      #expect(phone.drawn.says.contains(phone.time(next.lock)), at)
    }
    return canLockNow
  }

  private static func spans(_ nights: [Int: UsualHours.Hours], _ phone: Phone) -> [Span] {
    let tonight = Night(containing: phone.now, in: phone.calendar)
    return (-1...9).compactMap { ago in
      let night = tonight.adding(ago, in: phone.calendar)
      return nights[night.weekday(in: phone.calendar)].flatMap {
        night.span(lock: $0.lock, unlock: $0.unlock, in: phone.calendar)
      }
    }.sorted { $0.lock < $1.lock }
  }
}

extension Phone {
  func time(_ date: Date) -> String {
    Format.time(snapshot.clock(date)).replacingOccurrences(of: "\u{a0}", with: " ")
  }
}

extension Page {
  func label(_ id: String) -> String? {
    ([main].compactMap { $0 } + others).first { $0.id == id }?.label.text
      .replacingOccurrences(of: "\u{a0}", with: " ")
  }
}
