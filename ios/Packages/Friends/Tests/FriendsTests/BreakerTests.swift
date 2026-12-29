import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

@Suite struct BreakerTests {
  /// Only a note is refused in the night. A window paid for just after midnight has to wait for the
  /// morning, not be dropped.
  @Test func aGiftPaidForAfterMidnightStillArrives() async throws {
    let two = try await Pair()
    let sam = try two.ada.friend().id
    two.clock.now = at(11, 0, 10)
    await two.ada.tap(.give(.openSea, receipt: Data([7]), to: sam))
    for day in 11...16 {
      two.clock.now = at(day, 12)
      await two.ada.write()
      await two.both()
    }
    #expect(two.sam.now.gifts.count == 1)
  }

  @Test func aLoanIsGoneByTheNextEvening() async throws {
    let two = try await Pair()
    two.clock.now = at(10, 22)
    #expect(await two.ada.tap(.lend(.openSea, to: try two.ada.friend().id)))
    await two.sam.look()
    #expect(two.sam.now.lent != nil)
    two.clock.now = at(11, 20)
    await two.sam.look()
    #expect(two.sam.now.lent == nil)
  }

  /// Sent at 7 pm in Vancouver, and this phone gets no chance to fetch it until lunch the next day.
  @Test func yesterdaysGoToBedIsNotTodays() async throws {
    let two = try await Pair(samIn: "America/Vancouver")
    two.clock.now = at(10, 22)
    #expect(await two.sam.tap(.send(.goToBed, to: try two.sam.friend().id)))
    two.clock.now = at(11, 12, 30)
    await two.ada.look()
    #expect(two.ada.now.goToBed.isEmpty)
  }

  /// A link's answer can be fetched after the link stopped counting toward the 20.
  @Test func thereAreNeverMoreThanTwentyFriends() async throws {
    let office = StandInPostOffice()
    let clock = Clock(at(10, 12))
    let ada = Phone(office, clock)
    await ada.tap(.setLook(rooftops))
    #expect(await ada.tap(.begin))
    for n in 0..<19 {
      try await Pair.hang(ada, try await friend(office, clock), "Friend \(n)", "Ada")
    }
    guard case .link(let slow) = await ada.desk.invite("Slow", at: clock.now) else {
      Issue.record("no link")
      return
    }
    let zed = try await friend(office, clock)
    guard case .link(let theirs) = await zed.desk.invite("Ada", at: clock.now) else {
      Issue.record("no link")
      return
    }
    clock.now = at(16, 14)
    let late = try await friend(office, clock)
    #expect(await late.tap(.acceptInvitation(slow, named: "Ada", sea)))
    clock.now = at(18, 12)
    #expect(await ada.tap(.acceptInvitation(theirs, named: "Zed", sea)))
    await ada.look()
    #expect(ada.now.friends.count <= 20)
  }

  /// Gifts are kept for their receipts after they're hung. They mustn't crowd out the next one.
  @Test func theFiftyFirstGiftStillArrives() async throws {
    let two = try await Pair()
    let sam = try two.ada.friend().id
    for n in 1...51 {
      two.clock.now = at(10 + n, 12)
      #expect(await two.ada.tap(.give(.openSea, receipt: Data("receipt \(n)".utf8), to: sam)))
      await two.both()
      for gift in two.sam.now.gifts { await two.sam.tap(.doneWithPresent(gift.id)) }
    }
    #expect(two.sam.now.allGifts.count == 51)
  }

  private func friend(_ office: StandInPostOffice, _ clock: Clock) async throws -> Phone {
    let phone = Phone(office, clock)
    await phone.tap(.setLook(sea))
    #expect(await phone.tap(.begin))
    return phone
  }
}
