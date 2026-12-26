import Foundation
import Promises
import Testing

@testable import FriendsPages
@testable import InvitePages
@testable import Start
@testable import StartDevice

/// The app as it is while there's no server to write through.
@Suite(.timeLimit(.minutes(1))) @MainActor struct NoPostOfficeTests {
  private let clock = Clock(10, 19)

  private func someone() async -> Someone {
    let someone = Someone(nil, clock)
    await someone.open()
    return someone
  }

  @Test func friendsNoLongerStandIn() { #expect(!StandingIn.parts.contains(.friends)) }

  @Test func thePageSaysSoAndOffersNothing() async {
    let ada = await someone()
    for hour in [3, 9, 19, 23] {
      clock.turn(to: 11, hour)
      let page = ada.page(.friends)
      #expect(page.lead?.text.hasPrefix("Friends can’t be reached yet.") == true, "at \(hour)")
      #expect(page.main == nil && page.others.isEmpty && page.corner == nil && page.tab == .friends)
      #expect(!page.parts.contains { if case .friendWindows = $0 { true } else { false } })
    }
  }

  @Test func noOtherPageOfFriendsOffersAnythingEither() async {
    let ada = await someone()
    let words = InviteWords().notYet
    for id in FriendPages.pages where id != .stayingSafe {
      let page = ada.page(id)
      #expect(page.lead == words && page.main == nil && page.others.isEmpty, "\(id)")
    }
    for id in Invite.pages {
      let page = Invite.page(id, Invite.start(id, ada.now), ada.now)
      #expect(page.lead == words && page.main == nil && page.others.isEmpty, "\(id)")
    }
  }

  @Test func nobodyMadeUpIsThereAndNothingIsTakenOrKept() async throws {
    let ada = await someone()
    #expect(ada.now.friends.isEmpty && ada.friends.friends.isEmpty && ada.friends.windows.isEmpty)
    #expect(ada.now.myLook == nil)
    let link = try #require(URL(string: "https://example.invalid/w#x"))
    let all: [FriendCommand] = [
      .begin, .startFresh, .useHere, .invite("Samwise"), .openLink(link),
      .acceptInvitation(link, named: "Samwise", sea), .setLook(sea), .send(.goodnight, to: UUID()),
      .give(.openSea, receipt: Data([1]), to: UUID()), .turnOff,
    ]
    for command in all { #expect(await ada.send(command) == false, "\(command)") }
    #expect(ada.friends == FriendsNow(place: .unreachable, mayWrite: false))
    #expect(!ada.phone.files.contains { $0.contains("friends") })
    #expect(ada.phone.items.isEmpty)
  }

  @Test func theRestOfTheAppIsThereAndDeletingIsDone() async {
    let ada = await someone()
    #expect(ada.host.started.off.isEmpty && ada.host.started.reading.isEmpty)
    await ada.deleteEverything()
    #expect(ada.now.deletion == .done)
    #expect(ada.friends.place == .unreachable)
  }
}
