import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

struct NoteTests {
  @Test func aNoteShowsUntilNoonTheNextDay() async throws {
    let two = try await Pair()
    let (sam, adit) = (try two.adit.friend().id, try two.sam.friend().id)
    two.clock.now = at(10, 22)
    #expect(await two.adit.tap(.send(.sleepIn, to: sam)))
    await two.sam.look()
    #expect(two.sam.now.notes == [adit: .sleepIn])
    two.clock.now = at(11, 11, 59)
    #expect(two.sam.now.notes == [adit: .sleepIn])
    two.clock.now = at(11, 12)
    #expect(two.sam.now.notes.isEmpty)
  }

  @Test func goodMorningIsForThatDay() async throws {
    let two = try await Pair()
    two.clock.now = at(11, 8)
    #expect(await two.adit.tap(.send(.goodMorning, to: try two.adit.friend().id)))
    await two.sam.look()
    for (moment, shows) in [(at(11, 13), true), (at(11, 23, 59), true), (at(12, 0), false)] {
      two.clock.now = moment
      #expect(!two.sam.now.notes.isEmpty == shows, "\(moment)")
    }
  }

  @Test func theNewestNoteIsTheOneShown() async throws {
    let two = try await Pair()
    let (sam, adit) = (try two.adit.friend().id, try two.sam.friend().id)
    two.clock.now = at(10, 21)
    await two.adit.tap(.send(.bigDay, to: sam))
    await two.adit.tap(.send(.goodnight, to: sam))
    await two.sam.look()
    #expect(two.sam.now.notes == [adit: .goodnight])
    #expect(two.sam.desk.note(at: two.clock.now)?.1 == .goodnight)
    #expect(try !two.sam.window().lightIsOn)
  }

  @Test func theSameNoteGoesOnceANight() async throws {
    let two = try await Pair()
    let sam = try two.adit.friend().id
    let before = two.adit.letters.sent.count
    for _ in 0..<3 { #expect(await two.adit.tap(.send(.goodnight, to: sam))) }
    #expect(two.adit.letters.sent.count == before + 1)
    two.clock.now = at(11, 13)
    #expect(await two.adit.tap(.send(.goodnight, to: sam)))
    #expect(two.adit.letters.sent.count == before + 2)
  }

  @Test func goToBedIsForThisEvening() async throws {
    let two = try await Pair()
    let (sam, adit) = (try two.adit.friend().id, try two.sam.friend().id)
    two.clock.now = at(10, 22)
    await two.adit.tap(.send(.goToBed, to: sam))
    await two.sam.look()
    #expect(two.sam.now.goToBed == [adit] && two.sam.now.notes.isEmpty)
    // For someone still up after midnight too, and gone by the morning.
    two.clock.now = at(11, 4, 59)
    #expect(two.sam.now.goToBed == [adit])
    two.clock.now = at(11, 5)
    #expect(two.sam.now.goToBed.isEmpty)
  }

  @Test func goToBedOpenedInTheMorningIsNoNews() async throws {
    let two = try await Pair()
    two.clock.now = at(10, 22)
    await two.adit.tap(.send(.goToBed, to: try two.adit.friend().id))
    two.clock.now = at(11, 8)
    await two.sam.look()
    #expect(two.sam.now.goToBed.isEmpty && two.sam.now.notes.isEmpty)
  }

  @Test(arguments: [true, false])
  func goToBedCanBeSwitchedOff(forAll: Bool) async throws {
    let two = try await Pair()
    let (sam, adit) = (try two.adit.friend().id, try two.sam.friend().id)
    await two.sam.tap(forAll ? .mayTellMeToGoToBed(false) : .mayTell(adit, false))
    // It looks sent, and other notes still come.
    #expect(await two.adit.tap(.send(.goToBed, to: sam)))
    #expect(await two.adit.tap(.send(.bigDay, to: sam)))
    await two.sam.look()
    #expect(two.sam.now.goToBed.isEmpty && two.sam.now.notes == [adit: .bigDay])
  }

  @Test func threeSayGoToBedAndNoMore() async throws {
    let two = try await Pair()
    for n in 0..<4 {
      let friend = Phone(two.office, two.clock)
      try await Pair.hang(two.adit, friend, "F\(n)", "A")
      await friend.tap(.send(.goToBed, to: try friend.friend().id))
    }
    await two.adit.look()
    #expect(two.adit.now.goToBed.count == 3)
    // Answering one makes no room for another.
    await two.adit.tap(.doneWithGoToBed(two.adit.now.goToBed[0]))
    await two.sam.tap(.send(.goToBed, to: try two.sam.friend().id))
    await two.adit.look()
    #expect(two.adit.now.goToBed.count == 2)
  }

  /// Someone who flew home says goodnight by the clock where they are now.
  @Test func aGoodnightAfterAFlightStillCounts() async throws {
    let two = try await Pair(samIn: "Australia/Sydney", hung: false)
    two.clock.now = at(9, 18, 30)
    try await two.hang()
    two.clock.now = at(10, 21)
    two.sam.restart(zone: "America/Toronto")
    await two.sam.look()
    await two.adit.look()
    #expect(await two.sam.tap(.send(.goodnight, to: try two.sam.friend().id)))
    await two.adit.look()
    #expect(two.adit.now.notes.values.first == .goodnight)
  }

  // MARK: Turning in together

  @Test func aYesIsAgreedOnBothPhones() async throws {
    let two = try await Pair()
    let (sam, adit) = (try two.adit.friend().id, try two.sam.friend().id)
    let ten = at(10, 22)
    #expect(await two.adit.tap(.askToTurnIn(at: ten, with: sam)))
    #expect(two.adit.now.turnIns == [.init(friend: sam, at: ten, stage: .asked)])
    await two.sam.look()
    #expect(two.sam.now.turnIns == [.init(friend: adit, at: ten, stage: .theyAsk)])
    #expect(await two.sam.tap(.answerTurnIn(with: adit, yes: true)))
    await two.adit.look()
    #expect(two.adit.now.turnIns == [.init(friend: sam, at: ten, stage: .agreed)])
    #expect(two.sam.now.turnIns == [.init(friend: adit, at: ten, stage: .agreed)])
    two.clock.now = at(11, 12)
    #expect(two.adit.now.turnIns.isEmpty && two.sam.now.turnIns.isEmpty)
  }

  @Test func aNoIsNotTonight() async throws {
    let two = try await Pair()
    let (sam, adit) = (try two.adit.friend().id, try two.sam.friend().id)
    await two.adit.tap(.askToTurnIn(at: at(10, 22), with: sam))
    await two.sam.look()
    #expect(await two.sam.tap(.answerTurnIn(with: adit, yes: false)))
    #expect(two.sam.now.turnIns.isEmpty)
    await two.adit.look()
    #expect(two.adit.now.turnIns.map(\.stage) == [.notTonight])
    await two.adit.tap(.doneWithTurnIn(sam))
    #expect(two.adit.now.turnIns.isEmpty)
  }

  /// Both ask at once, for two times, and both say yes: the earlier one, on both phones.
  @Test func crossedYesesAreTheEarlierTime() async throws {
    let two = try await Pair()
    let (sam, adit) = (try two.adit.friend().id, try two.sam.friend().id)
    await two.adit.tap(.askToTurnIn(at: at(10, 22), with: sam))
    await two.sam.tap(.askToTurnIn(at: at(10, 23), with: adit))
    await two.both()
    #expect(await two.adit.tap(.answerTurnIn(with: sam, yes: true)))
    #expect(await two.sam.tap(.answerTurnIn(with: adit, yes: true)))
    await two.both()
    for phone in [two.adit, two.sam] {
      #expect(phone.now.turnIns.map(\.at) == [at(10, 22)])
      #expect(phone.now.turnIns.map(\.stage) == [.agreed])
    }
  }

  @Test func aTimeThatHasPassedCantBeAskedOrAnswered() async throws {
    let two = try await Pair()
    let (sam, adit) = (try two.adit.friend().id, try two.sam.friend().id)
    #expect(await !two.adit.tap(.askToTurnIn(at: at(10, 11), with: sam)))
    #expect(await !two.adit.tap(.askToTurnIn(at: at(12, 22), with: sam)))
    await two.adit.tap(.askToTurnIn(at: at(10, 22), with: sam))
    await two.sam.look()
    two.clock.now = at(10, 22, 1)
    #expect(two.sam.now.turnIns.isEmpty)
    #expect(await !two.sam.tap(.answerTurnIn(with: adit, yes: true)))
  }

  /// A yes to something this person never asked changes nothing.
  @Test func aYesOutOfNowhereIsNothing() {
    var turnIns = TurnIns()
    let ask = TurnIns.Ask(friend: UUID(), at: at(10, 22), night: night(10))
    turnIns.theySaidYes(to: ask)
    #expect(turnIns.all.isEmpty)
  }

  // MARK: Windows given

  @Test func aLoanIsForTonight() async throws {
    let two = try await Pair()
    #expect(await two.adit.tap(.lend(.openSea, to: try two.adit.friend().id)))
    await two.sam.look()
    let loan = try #require(two.sam.now.lent)
    #expect(loan.window == .openSea && loan.receipt == nil && two.sam.now.gifts.isEmpty)
    two.clock.now = at(12, 12)
    #expect(two.sam.now.lent == nil)
  }

  @Test func aGiftStaysUntilItsHungAndComesOnce() async throws {
    let two = try await Pair()
    let sam = try two.adit.friend().id
    let receipt = Data("a long receipt that ends in its own signature".utf8)
    #expect(await two.adit.tap(.give(.openSea, receipt: receipt, to: sam)))
    await two.sam.look()
    let gift = try #require(two.sam.now.gifts.first)
    #expect(gift.receipt == receipt)
    // Leaving whoever gave it doesn't take it away.
    await two.sam.tap(.takeDown(try two.sam.friend().id))
    two.clock.now = at(30, 12)
    #expect(two.sam.now.gifts == [gift])
    #expect(await two.sam.tap(.doneWithPresent(gift.id)))
    #expect(two.sam.now.gifts.isEmpty)
  }

  // MARK: The order

  @Test func mostInTouchComesFirstUntilTheyChoose() async throws {
    let two = try await Pair()
    let noor = Phone(two.office, two.clock)
    try await Pair.hang(two.adit, noor, "Noor", "A")
    let ids = (noor: try two.adit.friend("Noor").id, sam: try two.adit.friend("Samwise").id)
    await two.adit.tap(.send(.bigDay, to: ids.noor))
    #expect(two.adit.now.friends.map(\.name) == ["Noor", "Samwise"])
    await two.adit.tap(.send(.bigDay, to: ids.sam))
    await two.adit.tap(.send(.sleepIn, to: ids.sam))
    #expect(two.adit.now.friends.map(\.name) == ["Samwise", "Noor"])
    await two.adit.tap(.showFirst(.myOrder([ids.noor, ids.noor, UUID()])))
    #expect(two.adit.now.friends.map(\.name) == ["Noor", "Samwise"])
  }
}
