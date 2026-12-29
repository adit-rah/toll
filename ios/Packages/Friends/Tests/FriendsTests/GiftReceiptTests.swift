import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

/// A receipt says when its giver was awake and paid. Once it has been checked, none of it stays.
@Suite struct GiftReceiptTests {
  /// Laid out as Apple's are, with a time that could be found again.
  private let receipt = Data(
    #"{"transactionId":"2000000912345678","purchaseDate":1799640180000}.signature-AbCdEfGhIjKlMnOp"#
      .utf8)

  /// Everything of it that could be written down: the whole, any 8 bytes of it, plain or as base64.
  private func traces(in data: Data) -> [String] {
    let text = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\\/", with: "/")
    var found: [String] = []
    for start in 0...(receipt.count - 8) {
      let part = receipt.subdata(in: start..<start + 8)
      let plain = String(decoding: part, as: UTF8.self)
      if text.contains(plain) { found.append(plain) }
    }
    for shift in 0..<3 {
      let base = receipt.dropFirst(shift).base64EncodedString()
      for start in stride(from: 0, to: base.count - 12, by: 4) {
        let part = String(base.dropFirst(start).prefix(12))
        if text.contains(part) { found.append(part) }
      }
    }
    return found
  }

  private func kept(_ phone: Phone) throws -> Data {
    try #require(phone.store.state.withLock { $0.data })
  }

  @Test func onceCheckedNeitherPhoneKeepsAnyOfIt() async throws {
    let two = try await Pair()
    #expect(await two.ada.tap(.give(.openSea, receipt: receipt, to: try two.ada.friend().id)))
    #expect(try !traces(in: kept(two.ada)).isEmpty)
    await two.sam.look()
    let gift = try #require(two.sam.now.allGifts.first)
    #expect(gift.receipt == receipt)
    #expect(await two.sam.tap(.checkedGift(gift.id, isReal: true)))
    #expect(try traces(in: kept(two.sam)) == [])
    #expect(two.sam.now.gifts.map(\.window) == [.openSea])
    #expect(two.sam.now.allGifts.map(\.receipt) == [nil])
    // The sender hears that it came, with their next note, and drops its own.
    await two.sam.write()
    two.toSlot()
    await two.ada.look()
    #expect(try traces(in: kept(two.ada)) == [])
  }

  @Test func oneThatComesAgainAfterTheCheckBringsNoReceiptBack() async throws {
    let two = try await Pair()
    #expect(await two.ada.tap(.give(.openSea, receipt: receipt, to: try two.ada.friend().id)))
    await two.sam.look()
    let gift = try #require(two.sam.now.allGifts.first)
    #expect(await two.sam.tap(.checkedGift(gift.id, isReal: true)))
    // The answer is lost: nobody fetches it in time.
    two.clock.now = at(13, 13)
    await two.ada.look()
    await two.sam.look()
    #expect(try traces(in: kept(two.sam)) == [])
    #expect(two.sam.now.allGifts.count == 1)
    await two.sam.write()
    two.toSlot()
    await two.ada.look()
    #expect(two.ada.circle.given.isEmpty)
  }

  @Test func onePurchaseSignedAgainWithOtherBytesShowsOnce() async throws {
    let two = try await Pair()
    let ada = try two.ada.friend().id
    #expect(await two.ada.tap(.give(.openSea, receipt: receipt, to: ada)))
    await two.sam.look()
    let again = receipt + Data("-signed-again".utf8)
    #expect(await two.ada.tap(.give(.openSea, receipt: again, to: ada)))
    await two.sam.look()
    #expect(two.sam.now.allGifts.count == 1)
    // Both are answered, so the sender keeps neither.
    await two.sam.write()
    two.toSlot()
    await two.ada.look()
    #expect(two.ada.circle.given.isEmpty)
  }

  @Test func aCheckedGiftStaysWhenItsGiverIsTakenDownAndAForgedOneGoes() async throws {
    let two = try await Pair()
    let ada = try two.sam.friend().id
    #expect(await two.ada.tap(.give(.openSea, receipt: receipt, to: try two.ada.friend().id)))
    await two.sam.look()
    let gift = try #require(two.sam.now.allGifts.first)
    #expect(await two.sam.tap(.checkedGift(gift.id, isReal: true)))
    #expect(await two.sam.tap(.takeDown(ada)))
    #expect(two.sam.now.allGifts.map(\.window) == [.openSea])
    #expect(await two.sam.tap(.checkedGift(gift.id, isReal: false)))
    #expect(two.sam.now.allGifts.isEmpty)
    #expect(try traces(in: kept(two.sam)) == [])
  }
}
