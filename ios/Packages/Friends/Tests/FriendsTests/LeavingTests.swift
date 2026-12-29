import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

struct LeavingTests {
  /// Everything their phone shows about their friend, every 30 minutes for three days.
  private static func watch(_ two: Pair) async throws -> [String] {
    var seen: [String] = []
    let start = two.clock.now
    for step in 0..<144 {
      two.clock.now = start.addingTimeInterval(Double(step) * 1800)
      await two.both()
      let now = two.sam.now
      seen.append("\(step) \(now)")
    }
    return seen
  }

  /// The same as a friend who writes nothing.
  @Test func goingQuietCantBeTold() async throws {
    var seen: [[String]] = []
    for goes in [true, false] {
      let two = try await Pair()
      if goes { #expect(await two.ada.tap(.goQuiet(try two.ada.friend().id))) }
      seen.append(try await Self.watch(two))
    }
    #expect(seen[0] == seen[1])
  }

  @Test func nothingPassesOnceQuiet() async throws {
    let two = try await Pair()
    let id = try two.ada.friend().id
    await two.ada.tap(.goQuiet(id))
    let sent = two.ada.letters.sent.count
    #expect(try two.ada.friend().isQuiet)
    for note in Note.allCases { #expect(await !two.ada.tap(.send(note, to: id))) }
    #expect(await !two.ada.tap(.lend(.openSea, to: id)))
    #expect(await !two.ada.tap(.askToTurnIn(at: at(10, 23), with: id)))
    await two.ada.tap(.setLook(sea))
    await two.ada.tap(.shareTimeZone(false))
    await two.ada.look()
    #expect(two.ada.letters.sent.count == sent)
    // What they send looks sent, and nobody hears it.
    for note in Note.allCases {
      #expect(await two.sam.tap(.send(note, to: try two.sam.friend().id)))
    }
    await two.ada.look()
    #expect(two.ada.now.notes.isEmpty && two.ada.now.goToBed.isEmpty)
  }

  @Test func someoneQuietCanBeHeardAgain() async throws {
    let two = try await Pair()
    let id = try two.ada.friend().id
    await two.ada.tap(.goQuiet(id))
    #expect(await two.ada.tap(.hearAgain(id)))
    await two.both()
    // The way back to them is a greeting, held like anything that can wait.
    two.toSlot()
    await two.both()
    #expect(await two.sam.tap(.send(.talkTomorrow, to: try two.sam.friend().id)))
    #expect(await two.ada.tap(.send(.bigDay, to: id)))
    await two.both()
    #expect(two.ada.now.notes[id] == .talkTomorrow && two.sam.now.notes.values.first == .bigDay)
  }

  /// Whatever the hour someone is taken down, and whenever either phone looks, it's gone at noon.
  @Test(arguments: [0, 1, 3, 5, 6, 9, 12, 15, 20, 23])
  func aWindowComesDownAtNoonWhateverTheHour(hour: Int) async throws {
    let two = try await Pair()
    two.clock.now = at(12, hour, 10)
    await two.sam.look()
    #expect(await two.ada.tap(.takeDown(try two.ada.friend().id)))
    #expect(two.ada.now.friends.isEmpty)
    for step in 1..<96 {
      two.clock.now = at(12, hour, 10).addingTimeInterval(Double(step) * 1800)
      let before = two.sam.now.friends.count
      await two.both()
      #expect(two.sam.now.friends.count == before, "looking changed something")
      let noon = calendar().component(.hour, from: two.clock.now) == 12
      if two.sam.now.friends.isEmpty {
        #expect(noon)
        return
      }
    }
    Issue.record("it's still up")
  }

  @Test func someoneTakenDownIsHeardNoMore() async throws {
    let two = try await Pair()
    let ada = try two.sam.friend().id
    await two.ada.tap(.takeDown(try two.ada.friend().id))
    #expect(await two.sam.tap(.send(.goToBed, to: ada)))
    await two.ada.look()
    #expect(two.ada.now.goToBed.isEmpty && two.ada.now.friends.isEmpty)
  }

  /// A link that reached them some other way doesn't bring them back. That's for the person to say.
  @Test(arguments: [true, false])
  func someoneTakenDownNeverComesBackByThemselves(yes: Bool) async throws {
    let two = try await Pair()
    await two.ada.tap(.takeDown(try two.ada.friend().id))
    two.clock.now = at(12, 13)
    await two.both()
    guard case .link(let link) = await two.ada.desk.invite("Noor", at: two.clock.now) else {
      Issue.record("no link")
      return
    }
    #expect(await two.sam.tap(.acceptInvitation(link, named: "Ada", sea)))
    two.clock.now += 16 * 60
    await two.both()
    #expect(two.ada.now.friends.isEmpty && two.ada.now.justHung.isEmpty)
    #expect(two.ada.now.wantsBack.map(\.name) == ["Noor"])
    let back = try #require(two.ada.now.wantsBack.first)
    #expect(await two.ada.tap(.letBack(back.id, yes)))
    await two.both()
    #expect(two.ada.now.wantsBack.isEmpty)
    #expect(two.ada.now.friends.count == (yes ? 1 : 0))
    // On their phone it's as if nobody had answered yet, until the link would have ended.
    #expect(two.sam.now.friends.count == 1)
  }

  @Test func removingSomeoneEndsWaitingLinksAndSaysSo() async throws {
    let two = try await Pair()
    _ = await two.ada.desk.invite("Noor", at: two.clock.now)
    #expect(two.ada.now.invited.map(\.hasEnded) == [false])
    await two.ada.tap(.takeDown(try two.ada.friend().id))
    #expect(two.ada.now.invited.map(\.hasEnded) == [true])
  }

  /// At 1:00 am, offline and with no room on the iPhone, it still counts at once.
  @Test func leavingCountsAtAnyHourAndWithoutRoom() async throws {
    let two = try await Pair()
    two.clock.now = at(11, 1)
    two.ada.store.state.withLock { $0.isFull = true }
    #expect(await two.ada.tap(.goQuiet(try two.ada.friend().id)))
    #expect(two.ada.letters.state.withLock { $0.refused.count } == 1)
    #expect(try two.ada.friend().isQuiet)
    #expect(two.ada.letters.sent.allSatisfy { $0.at < at(11, 0) })
  }

  /// Said with no internet, and then they were left: it never goes. That they were taken down does.
  @Test(arguments: [true, false])
  func whatWaitedForSomeoneLeftNeverGoes(quiet: Bool) async throws {
    let two = try await Pair()
    let id = try two.ada.friend().id
    await two.office.goDown()
    #expect(await two.ada.tap(.send(.bigDay, to: id)))
    #expect(await two.ada.tap(quiet ? .goQuiet(id) : .takeDown(id)))
    await two.office.goDown(false)
    await two.both()
    #expect(two.sam.now.notes.isEmpty)
    // It's held until 6 pm, and like any change it shows at the next noon.
    two.clock.now = at(10, 20)
    await two.both()
    two.clock.now = at(11, 12)
    await two.both()
    #expect(two.sam.now.friends.count == (quiet ? 1 : 0))
  }

  @Test func turningOffTakesEverythingAndKeepsTheWindow() async throws {
    let two = try await Pair()
    #expect(await two.ada.tap(.turnOff))
    #expect(two.ada.now.place == .off && two.ada.now.friends.isEmpty)
    #expect(two.ada.now.settings.look == rooftops)
    two.ada.restart()
    #expect(two.ada.now.place == .off && two.ada.now.friends.isEmpty)
    // Their phone goes on by the clock.
    #expect(await two.sam.tap(.send(.goodnight, to: try two.sam.friend().id)))
    #expect(two.sam.now.friends.count == 1)
  }

  /// Removed on another iPhone of theirs.
  @Test func someoneCancelledElsewhereIsGoneHere() async throws {
    let two = try await Pair()
    let pass = try #require(two.ada.circle.people.first?.myPass)
    two.ada.letters.state.withLock { $0.cancelled = [pass] }
    await two.ada.look()
    #expect(two.ada.now.friends.isEmpty)
  }
}
