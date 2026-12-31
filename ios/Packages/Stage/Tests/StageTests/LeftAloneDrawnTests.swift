#if os(macOS)
  import Foundation
  import Look
  import Pages
  import Promises
  import StandIns
  import SwiftUI
  import Testing

  @testable import Stage

  /// What a phone left alone shows, drawn, after the real 30 seconds. All at once, since it's waiting.
  @MainActor @Suite struct LeftAloneDrawnTests {
    static let morning = Snapshot.standIn(at: TimeOfDay(8, 0), state: .open)
    private static let alone = Metrics.HalfAsleep.fadeAfterSeconds

    private func wait(_ seconds: Double) async throws {
      try await Task.sleep(for: .seconds(seconds))
    }

    /// Waits until it's black, however long the Mac takes to draw that, and says when it was.
    private func black(_ phone: Phone) async throws -> ContinuousClock.Instant {
      let ends = ContinuousClock.now + .seconds(Self.alone * 4)
      while ContinuousClock.now < ends {
        try await wait(0.25)
        let seen = ContinuousClock.now
        if try phone.drawn().isBlack { return seen }
      }
      throw NeverBlack()
    }

    private struct NeverBlack: Error {}

    /// Black, and not before its time.
    private func black() async throws -> Phone {
      let made = ContinuousClock.now
      let phone = Phone(Phone.night)
      #expect(try await black(phone) - made >= .seconds(Self.alone), "too soon")
      return phone
    }

    @Test func itGoesBlackAndComesBack() async throws {
      async let asked: Void = pageAskedFor()
      async let morning: Void = theMorning()
      async let call: Void = aCall()
      async let early: Void = aCallBeforeItIsBlack()
      async let friend: Void = byDay()
      _ = try await (asked, morning, call, early, friend)
    }

    /// A notification is tapped.
    private func pageAskedFor() async throws {
      let phone = try await black()
      phone.take(.open(.settings))
      #expect(try await !phone.still().isBlack, "a page that was asked for")
      phone.close()
    }

    private func theMorning() async throws {
      let phone = try await black()
      phone.turns(to: Self.morning)
      #expect(try await !phone.still().isBlack, "the morning")
      phone.close()
    }

    /// A call over the black page: once it's over they're back, and the page is there.
    private func aCall() async throws {
      let phone = try await black()
      phone.now.phase = .inactive
      try await wait(1)
      phone.now.phase = .active
      #expect(try await !phone.still().isBlack, "after a call")
      phone.close()
    }

    /// Whoever comes back from a call has all of the time again.
    private func aCallBeforeItIsBlack() async throws {
      let phone = Phone(Phone.night)
      try await wait(10)
      phone.now.phase = .inactive
      try await wait(2)
      let back = ContinuousClock.now
      phone.now.phase = .active
      #expect(try await black(phone) - back >= .seconds(Self.alone), "right after a call")
      phone.close()
    }

    /// In the evening, with no lock on.
    private func byDay() async throws {
      let phone = Phone()
      try await wait(Self.alone + 5)
      #expect(try !phone.drawn().isBlack, "with no lock")
      #expect(phone.now.dimmed == 0)
      phone.close()
    }

    /// Left half-way through a change, and opened again once the hour has turned.
    @Test(arguments: [0.02, 0.1, 0.25, 0.6], [PageID.settings, .question])
    func leftHalfWayTheNextLookIsWhole(after: Double, page: PageID) async throws {
      await Turns.take()
      defer { Turns.give() }
      let moments = [
        (Phone.evening, Phone.night), (Phone.night, Self.morning), (Phone.evening, Self.morning),
      ]
      let lives = moments.map { first, then in
        Task {
          let phone = Phone(first)
          _ = try await phone.still()
          phone.take(.open(page))
          try await wait(after)
          phone.now.phase = .background
          try await wait(0.3)
          phone.now.moment = then
          try await wait(0.3)
          phone.now.phase = .active
          try await isWhole(phone, "\(page.rawValue) left after \(after) s")
        }
      }
      for life in lives { try await life.value }
    }

    /// The lock and its undoing asked for as fast as the clock can turn, and then left there.
    @Test(arguments: [0.0, 0.05, 0.2, 0.5])
    func lockedUndoneAndLockedAgainItEndsWhole(wait: Double) async throws {
      await Turns.take()
      defer { Turns.give() }
      let lives = [Phone.night, Phone.evening].map { last in
        Task {
          let phone = Phone()
          _ = try await phone.still()
          for moment in [Phone.night, Phone.evening, Phone.night, Phone.evening, last] {
            phone.turns(to: moment)
            try await self.wait(wait)
          }
          try await isWhole(phone, "a turn each \(wait) s")
        }
      }
      for life in lives { try await life.value }
    }

    private func isWhole(_ phone: Phone, _ what: String) async throws {
      let (ends, whole) = (try await phone.still(), try await phone.now.whole())
      #expect(ends.differs(from: whole) < 0.002, "\(what): \(ends.apart(from: whole))")
      phone.close()
    }
  }
#endif
