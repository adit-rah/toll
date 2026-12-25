import Foundation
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
    let lock = person.asleep.adding(-30)
    // From a Thursday to a Sunday, so both edges of the weekend are in it.
    for day in [7, 8, 9, 10] {
      for time in [
        lock.adding(-180), lock.adding(-5), lock, lock.adding(5), lock.adding(90),
        person.awake.adding(-60), person.awake, person.awake.adding(5), person.awake.adding(180),
      ] {
        for button in ["tomorrow", "lock-now"] {
          let phone = await Phone(person.timeZone, day: day, time.hour, time.minute)
          let at = "\(way.rawValue), the \(day)th at \(Format.time(time)), \(button)"
          let canLockNow = try await walk(phone, Walker(person, way), button, at)
          // There was one way to start, so the second walk would be the same.
          if !canLockNow { break }
        }
      }
    }
  }

  /// True when "Lock now" was offered too.
  private func walk(_ phone: Phone, _ walker: Walker, _ button: String, _ said: String) async throws
    -> Bool
  {
    let at = Comment(rawValue: said)
    let named = await walker.walk(phone)
    try #require(phone.page == .firstPlan, at)
    let plan = phone.drawn
    let promised = Clock.nights(plan)
    #expect(promised.count == 7, "\(plan.says) \(at)")
    #expect(!named.isEmpty, at)
    for said in named {
      for evening in said.evenings {
        #expect(promised[evening]?.lock == said.lock, "\(said.page): \(said.words) \(at)")
        #expect(said.unlock == nil || promised[evening]?.unlock == said.unlock, at)
      }
    }
    // Nobody has agreed to anything yet.
    let end = phone.now + 8 * 86_400
    #expect(phone.lock.shut(until: end).isEmpty, at)

    let spans = Self.spans(promised, phone)
    let on = spans.first { $0.contains(phone.now) }
    var held = spans.filter { $0.lock > phone.now }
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
