import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

/// The same made-up days twice. What's said on purpose is the same both times. The second time she's
/// also up at every odd hour: opening the app, reading, putting things away, trying to write.
struct TwoNightsTests {
  private struct Dice {
    var state: UInt64
    mutating func roll(_ sides: Int) -> Int {
      state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
      return Int((state >> 33) % UInt64(sides))
    }
  }

  @Test(arguments: 0..<20)
  func beingUpIsNowhereOnTheOtherPhone(seed: Int) async throws {
    var seen: [[String]] = []
    for isUp in [false, true] { seen.append(try await days(seed, isUp: isUp)) }
    let differ = zip(seen[0], seen[1]).first { $0 != $1 }
    #expect(differ == nil, "\(String(describing: differ))")
  }

  private func days(_ seed: Int, isUp: Bool) async throws -> [String] {
    let zones = ["America/Toronto", "Asia/Kolkata", "Europe/London", "America/Vancouver"]
    let two = try await Pair(samIn: zones[seed % 4], hung: false)
    two.clock.now = at(9, 18, 30)
    try await two.hang()
    let (sam, ada) = (try two.ada.friend().id, try two.sam.friend().id)
    var said = Dice(state: UInt64(seed) &* 77 &+ 1)
    var silent = Dice(state: UInt64(seed) &* 131 &+ 9)
    var lines: [String] = []
    for step in 0..<(4 * 24 * 3) {
      let now = at(9, 19).addingTimeInterval(Double(step) * 1200)
      two.clock.now = now
      let hour = calendar().component(.hour, from: now)
      // Both of them, and the same in both runs.
      if said.roll(9) == 0, hour >= 5 {
        await two.ada.tap(Self.onPurpose(said.roll(8), sam, now))
      }
      if said.roll(9) == 0 { await two.sam.tap(Self.onPurpose(said.roll(8), ada, now)) }
      // Every phone is woken twice a day, as iPhone does.
      if hour == 9 || hour == 21 { await two.ada.look() }
      if isUp, silent.roll(3) == 0 { await Self.quietly(silent.roll(9), two.ada, sam, now) }
      await two.sam.look()
      lines.append("\(now.ISO8601Format()) \(two.sam.now)")
    }
    return lines
  }

  private static func onPurpose(_ number: Int, _ friend: UUID, _ now: Date) -> FriendCommand {
    switch number {
    case 0...5: .send(Note.allCases[number], to: friend)
    case 6: .askToTurnIn(at: now.addingTimeInterval(5400), with: friend)
    default: .lend(.openSea, to: friend)
    }
  }

  /// Nothing here is meant for the friend.
  private static func quietly(_ number: Int, _ phone: Phone, _ friend: UUID, _ now: Date) async {
    switch number {
    case 0: await phone.tap(.nameThem(friend, "Someone \(now)"))
    case 1: await phone.tap(.pin(friend, true))
    case 2: await phone.tap(.doneWithGoToBed(friend))
    case 3: await phone.tap(.doneWithTurnIn(friend))
    case 4: await phone.tap(.showFirst(.myOrder([friend])))
    case 5: if let lent = phone.now.lent { await phone.tap(.doneWithPresent(lent.id)) }
    case 6: await phone.tap(.sawHung(friend))
    case 7:
      if calendar().component(.hour, from: now) < 5 {
        await phone.tap(.send(.talkTomorrow, to: friend))
        await phone.tap(.answerTurnIn(with: friend, yes: true))
      }
    default: phone.restart()
    }
    await phone.look()
  }
}
