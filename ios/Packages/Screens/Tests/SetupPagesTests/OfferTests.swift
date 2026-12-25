import Foundation
import Promises
import Testing

@testable import SetupPages

/// A nap and a 10-day test, each an offer of its own, after every way through setup. The plan and the
/// messages are the real ones.
@Suite struct OfferTests {
  static let both: Set<String> = ["nap-before", "try-no-coffee"]

  /// Without this the tests below would pass for the wrong reason.
  @Test func withNothingTickedBothAreOffered() async {
    let phone = await SafetyTests.shortSleeper([])
    #expect(phone.cards() == [])
    await SafetyTests.health(phone, "no")
    #expect(phone.cards() == Self.both)
    await SafetyTests.health(phone, "yes")
    #expect(phone.cards() == [])
    await SafetyTests.health(phone, "no")
    await SafetyTests.health(phone, "skip")
    #expect(phone.cards() == [])
  }

  @Test(arguments: ["often", "less", "unsure", nil])
  func troubleSleepingNeverBringsOne(often: String?) async {
    let phone = await SafetyTests.shortSleeper([.losesTrack, .troubleSleeping], often: often)
    await SafetyTests.health(phone, "no")
    for _ in 0..<30 {
      #expect(phone.cards() == [])
      _ = await phone.live(1)
    }
  }

  @Test func tickedLaterItStopsThemAndUntickedTheyComeBack() async {
    let phone = await SafetyTests.shortSleeper([])
    await SafetyTests.health(phone, "no")
    #expect(phone.cards() == Self.both)
    phone.page = .keepsUp
    phone.state = Setup.start(.keepsUp, phone.snapshot)
    await phone.choose("keeps", "troubleSleeping")
    #expect(phone.cards() == [])
    await phone.choose("keeps", "troubleSleeping")
    #expect(phone.cards() == Self.both)
  }

  @Test func justTheLockBringsNeither() async {
    let phone = await Phone()
    phone.sleeps(.init(0, 40), .init(7))
    phone.page = .keepsUp
    await phone.tap("lock-only")
    await phone.tap("just-lock")
    await SafetyTests.finish(phone)
    await SafetyTests.health(phone, "no")
    #expect(phone.cards() == [])
  }
}
