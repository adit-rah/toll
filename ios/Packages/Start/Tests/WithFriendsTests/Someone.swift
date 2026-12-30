import Foundation
import FriendsPages
import InvitePages
import Pages
import PostOffice
import Promises
import Testing

@testable import Start

/// Someone with the app open, who only does what a page or a notification lets them.
@MainActor final class Someone {
  let phone: PhoneWithFriends
  let host: AppHost
  let clock: Clock

  convenience init(_ wire: (any Wire)?, _ clock: Clock) {
    self.init(on: PhoneWithFriends(wire, clock), clock)
  }

  /// The app is opened on a phone that has been used before.
  init(on phone: PhoneWithFriends, _ clock: Clock, keepers: [any HostedPart] = []) {
    self.phone = phone
    self.clock = clock
    host = AppHost(
      Starter(phone, patience: .milliseconds(100)), phone: AsksNobody(), keepers: keepers,
      sky: .toronto,
      clock: { clock.now }, calendar: { .autoupdatingCurrent })
  }

  var now: Snapshot { host.snapshot() }
  var friends: FriendsNow { now.friendsNow }

  /// At every return to the front.
  func open() async {
    await host.refresh()
    await host.fillIn()
  }

  /// Opens the app until what a friend sent is in. Nothing on a page waits for it.
  func open(until isIn: (FriendsNow) -> Bool, _ line: SourceLocation = #_sourceLocation) async {
    for _ in 0..<40 {
      await open()
      for _ in 0..<25 where !isIn(friends) { try? await Task.sleep(for: .milliseconds(10)) }
      if isIn(friends) { return }
    }
    Issue.record("it never came", sourceLocation: line)
  }

  /// False when the page is told that nothing came of it.
  @discardableResult
  func send(_ command: FriendCommand) async -> Bool {
    await host.carryOut(.send(.friends(command))) == nil
  }

  /// A tap on one of the friends' own pages.
  func tap(_ input: PageInput, on page: PageID, _ friend: UUID? = nil) async {
    var state = FriendPages.start(page, now)
    if let friend { _ = FriendPages.tap(.tap(friend.uuidString), on: .friends, &state, now) }
    for step in FriendPages.tap(input, on: page, &state, now) { _ = await host.carryOut(step) }
  }

  func page(_ id: PageID) -> Page { FriendPages.page(id, FriendPages.start(id, now), now) }

  func deleteEverything() async { _ = await host.carryOut(.send(.lock(.deleteEverything))) }
}

private struct AsksNobody: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

let rooftops = WindowLook(window: .rooftops, shape: .panes, frame: .white)
let sea = WindowLook(window: .openSea, shape: .arch, frame: .wood)

/// Two people whose windows are up at each other's, by a link one of them sent.
@MainActor struct TwoFriends {
  let office = MadeUpOffice()
  let clock = Clock(10, 12)
  let ada: Someone
  let sam: Someone

  init() async throws {
    ada = Someone(office, clock)
    sam = Someone(office, clock)
    for (one, look) in [(ada, rooftops), (sam, sea)] {
      await one.open()
      #expect(await one.send(.startFresh))
      #expect(await one.send(.setLook(look)))
    }
    #expect(await ada.send(.invite("Samwise")))
    guard case .link(let link) = ada.friends.newLink else {
      Issue.record("no link")
      return
    }
    #expect(await sam.send(.openLink(link)))
    guard case .window = sam.friends.joining else {
      Issue.record("the link opens nothing")
      return
    }
    #expect(await sam.send(.acceptInvitation(link, named: "Adaline", sea)))
    clock.answerArrives()
    await ada.open { $0.friends.count == 1 }
    await sam.open { !$0.friends.isEmpty }
  }

  var samAtAdas: UUID { get throws { try #require(ada.friends.friends.first).id } }
  var adaAtSams: UUID { get throws { try #require(sam.friends.friends.first).id } }
}
