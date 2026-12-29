import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

/// A gift was paid for, and the server keeps it for 2 days.
@Suite struct GiftTests {
  private func gifts(_ phone: Phone) -> [Date] {
    phone.letters.sent.filter { if case .gift = $0.content { true } else { false } }.map(\.at)
  }

  @Test func oneNobodyFetchedGoesAgain() async throws {
    let two = try await Pair()
    let before = two.ada.now
    #expect(await two.ada.tap(.give(.openSea, receipt: Data([7]), to: try two.ada.friend().id)))
    for day in 11...14 {
      two.clock.now = at(day, 12)
      await two.ada.look()
      await two.ada.write()
      // Whoever gave it sees nothing of that.
      #expect(two.ada.now.gifts == before.gifts && two.ada.now.friends == before.friends)
    }
    #expect(gifts(two.ada) == [at(10, 12), at(13, 12)])
    await two.sam.look()
    #expect(two.sam.now.gifts.map(\.window) == [.openSea])
    // Now it's known to have come, with their next note, and it never goes again.
    await two.sam.write()
    two.toSlot()
    await two.ada.look()
    #expect(two.ada.circle.given.isEmpty)
    two.clock.now = at(28, 12)
    await two.ada.write()
    await two.both()
    #expect(gifts(two.ada).count == 2 && two.sam.now.gifts.count == 1)
  }

  @Test func oneThatCameTwiceIsThereOnce() async throws {
    let two = try await Pair()
    #expect(await two.ada.tap(.give(.openSea, receipt: Data([7]), to: try two.ada.friend().id)))
    await two.sam.look()
    #expect(await two.sam.tap(.doneWithPresent(try #require(two.sam.now.gifts.first).id)))
    // The answer is lost: nobody fetches it in time.
    two.clock.now = at(13, 13)
    await two.ada.look()
    await two.sam.look()
    #expect(two.sam.now.gifts.isEmpty)
    await two.sam.write()
    two.toSlot()
    await two.ada.look()
    #expect(two.ada.circle.given.isEmpty)
  }

  @Test func itGoesMoreRarelyEachTime() async throws {
    let two = try await Pair()
    #expect(await two.ada.tap(.give(.openSea, receipt: Data([7]), to: try two.ada.friend().id)))
    for day in 11...120 {
      two.clock.now = at(day, 12)
      await two.ada.look()
      await two.ada.write()
    }
    let days = gifts(two.ada).map { calendar().dateComponents([.day], from: at(10, 0), to: $0).day }
    #expect(days == [0, 3, 9, 21, 45, 73, 101])
  }

  /// To answer would tell them that they're still heard.
  @Test func nobodyLeftQuietOrTakenDownIsAnswered() async throws {
    for leave in [FriendCommand.goQuiet, FriendCommand.takeDown] {
      let two = try await Pair()
      let ada = try two.sam.friend().id
      #expect(await two.sam.tap(leave(ada)))
      #expect(await two.ada.tap(.give(.openSea, receipt: Data([7]), to: try two.ada.friend().id)))
      let sent = two.sam.letters.sent.count
      await two.sam.look()
      #expect(two.sam.now.gifts.isEmpty)
      #expect(two.sam.letters.sent.count == sent)
    }
  }

  @Test func theAnswerWaitsForMorning() async throws {
    let two = try await Pair()
    two.clock.now = at(10, 23, 50)
    #expect(await two.ada.tap(.give(.openSea, receipt: Data([7]), to: try two.ada.friend().id)))
    await two.sam.look()
    for letter in two.sam.letters.sent {
      #expect(!(0..<5).contains(calendar().component(.hour, from: letter.at)))
    }
    #expect(two.ada.now.gifts.isEmpty && two.ada.now.notes.isEmpty)
  }

  @Test func whoeverTakesThemDownStopsGiving() async throws {
    let two = try await Pair()
    let sam = try two.ada.friend().id
    #expect(await two.ada.tap(.give(.openSea, receipt: Data([7]), to: sam)))
    #expect(await two.ada.tap(.takeDown(sam)))
    two.clock.now = at(20, 12)
    await two.ada.look()
    #expect(gifts(two.ada).count == 1 && two.ada.circle.given.isEmpty)
  }

  /// Hung, put away, given by someone who's gone, or with Friends turned off: it was paid for.
  @Test func itsReceiptStays() async throws {
    let two = try await Pair()
    #expect(await two.ada.tap(.give(.openSea, receipt: Data([7]), to: try two.ada.friend().id)))
    await two.sam.look()
    let gift = try #require(two.sam.now.gifts.first)
    #expect(await two.sam.tap(.doneWithPresent(gift.id)))
    #expect(two.sam.now.gifts.isEmpty && two.sam.now.allGifts == [gift])
    #expect(await two.sam.tap(.takeDown(gift.friend)))
    #expect(two.sam.now.allGifts == [gift])
    #expect(await two.sam.tap(.turnOff))
    two.sam.restart()
    #expect(two.sam.now.gifts.isEmpty && two.sam.now.allGifts.map(\.receipt) == [Data([7])])
  }

  /// Paid for in the night. It goes once, with the next thing sent to them by day, and it's announced
  /// as any gift is.
  @Test func oneFromTheNightGoesWithTheNextNoteAndIsStillNews() async throws {
    let two = try await Pair()
    two.clock.now = at(11, 0, 10)
    #expect(await two.ada.tap(.give(.openSea, receipt: Data([7]), to: try two.ada.friend().id)))
    for (day, hour) in [(11, 9), (11, 13), (11, 23), (12, 9)] {
      two.clock.now = at(day, hour)
      await two.ada.look()
      #expect(gifts(two.ada).isEmpty)
    }
    two.clock.now = at(12, 13)
    await two.ada.write()
    #expect(gifts(two.ada) == [two.clock.now])
    let again = two.ada.letters.sent.compactMap {
      if case .gift(_, _, let again) = $0.content { again } else { nil }
    }
    #expect(again == [false])
    #expect(two.ada.circle.given.map(\.isUnsent) == [nil])
  }

  /// Lent in the morning, it's for the night to come.
  @Test func aLoanFromTheMorningStaysThroughTheNight() async throws {
    let two = try await Pair()
    two.clock.now = at(11, 9)
    #expect(await two.ada.tap(.lend(.openSea, to: try two.ada.friend().id)))
    for hour in [10, 13, 23] {
      two.clock.now = at(11, hour)
      await two.sam.look()
      #expect(two.sam.now.lent != nil, "\(hour)")
    }
    two.clock.now = at(12, 9)
    #expect(two.sam.now.lent == nil)
  }

  /// The same evening, however far away it was sent from.
  @Test(arguments: ["America/Vancouver", "Europe/London", "Asia/Tokyo", "Australia/Sydney"])
  func goToBedFromFarAwayIsForThisEvening(zone: String) async throws {
    // By day in all of them.
    let two = try await Pair(samIn: zone, hung: false)
    two.clock.now = at(9, 18, 30)
    try await two.hang()
    let hour = zone == "Europe/London" ? 18 : 22
    two.clock.now = at(10, hour)
    #expect(await two.sam.tap(.send(.goToBed, to: try two.sam.friend().id)))
    await two.ada.look()
    #expect(two.ada.now.goToBed.count == 1)
  }
}
