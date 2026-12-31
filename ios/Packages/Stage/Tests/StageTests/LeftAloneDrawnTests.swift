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
  @MainActor @Suite(.serialized) struct LeftAloneDrawnTests {
    static let morning = Snapshot.standIn(at: TimeOfDay(8, 0), state: .open)
    private static let alone = Metrics.HalfAsleep.fadeAfterSeconds

    private func wait(_ seconds: Double) async throws {
      try await Task.sleep(for: .seconds(seconds))
    }

    private func black() async throws -> Phone {
      let phone = Phone(at: .tonight, Phone.night)
      try await wait(Self.alone - 3)
      #expect(try !phone.drawn().isBlack, "too soon")
      try await wait(5)
      #expect(try phone.drawn().isBlack, "it goes black")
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
      try await Phone.rest()
      #expect(try !phone.drawn().isBlack, "a page that was asked for")
      phone.close()
    }

    private func theMorning() async throws {
      let phone = try await black()
      phone.turns(to: Self.morning)
      try await Phone.rest()
      #expect(try !phone.drawn().isBlack, "the morning")
      phone.close()
    }

    /// A call over the black page: once it's over they're back, and the page is there.
    private func aCall() async throws {
      let phone = try await black()
      phone.now.phase = .inactive
      try await wait(1)
      phone.now.phase = .active
      try await Phone.rest()
      #expect(try !phone.drawn().isBlack, "after a call")
      phone.close()
    }

    /// Time under a call isn't time left alone.
    private func aCallBeforeItIsBlack() async throws {
      let phone = Phone(at: .tonight, Phone.night)
      try await wait(5)
      phone.now.phase = .inactive
      try await wait(Self.alone)
      phone.now.phase = .active
      try await wait(5)
      #expect(try !phone.drawn().isBlack, "right after a call")
      try await wait(Self.alone - 3)
      #expect(try phone.drawn().isBlack, "and then left alone")
      phone.close()
    }

    /// In the evening, with no lock on.
    private func byDay() async throws {
      let phone = Phone()
      try await wait(Self.alone + 2)
      #expect(try !phone.drawn().isBlack, "with no lock")
      #expect(phone.now.dimmed == 0)
      phone.close()
    }

    /// Left half-way through a change, and opened again once the hour has turned.
    @Test(arguments: [0.02, 0.1, 0.25, 0.6], [PageID.settings, .question])
    func leftHalfWayTheNextLookIsWhole(after: Double, page: PageID) async throws {
      for (first, then) in [
        (Phone.evening, Phone.night), (Phone.night, Self.morning), (Phone.evening, Self.morning),
      ] {
        let phone = Phone(at: .tonight, first)
        try await Phone.rest()
        phone.take(.open(page))
        try await wait(after)
        phone.now.phase = .background
        try await wait(0.3)
        phone.now.moment = then
        try await wait(0.3)
        phone.now.phase = .active
        try await Phone.rest()
        // The light may still be on its way after that.
        try await wait(4)
        let fresh = Phone(at: page, then)
        try await Phone.rest()
        let differs = try phone.drawn().differs(from: fresh.drawn())
        #expect(differs < 0.002, "\(page.rawValue) left after \(after) s")
        phone.close()
        fresh.close()
      }
    }

    /// The lock and its undoing asked for as fast as the clock can turn, and then left there.
    @Test func lockedUndoneAndLockedAgainItEndsWhole() async throws {
      for wait in [0.0, 0.05, 0.2, 0.5] {
        for last in [Phone.night, Phone.evening] {
          let phone = Phone()
          try await Phone.rest()
          for moment in [Phone.night, Phone.evening, Phone.night, Phone.evening, last] {
            phone.turns(to: moment)
            try await self.wait(wait)
          }
          try await self.wait(8)
          let fresh = Phone(at: .tonight, last)
          try await Phone.rest()
          let differs = try phone.drawn().differs(from: fresh.drawn())
          #expect(differs < 0.002, "a turn each \(wait) s")
          phone.close()
          fresh.close()
        }
      }
    }
  }
#endif
