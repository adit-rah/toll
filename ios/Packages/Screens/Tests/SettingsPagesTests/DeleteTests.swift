import Foundation
import Promises
import StandIns
import Testing

@testable import SettingsPages

@Suite struct DeleteTests {
  static func page(_ id: PageID, _ deleting: Deleting? = nil) -> Page {
    var now = at(18, 20)
    now.own[.deleting] = deleting
    return DeleteAll.page(id, .init(), now)
  }

  static func tap(_ id: String, on page: PageID, _ deleting: Deleting? = nil) -> [PageStep] {
    var now = at(18, 20)
    now.own[.deleting] = deleting
    var state = DeleteAll.State()
    return DeleteAll.tap(.tap(id), on: page, &state, now)
  }

  @Test func itAsksOnceAndSaysWhatGoesAndWhatStays() {
    let page = Self.page(.deleteEverything)
    #expect(page.title?.text == "Delete everything Dusk has worked out?")
    #expect(page.lead?.text == "You can’t undo this.")
    #expect(page.main == PageButton("delete", "Delete".phrase, .delete))
    #expect(page.buttons == ["Delete", "Cancel"])
    #expect(page.texts == ["What goes", "What stays"])
    #expect(page.bullets.contains { $0.contains("Any locked apps unlock first") })
    #expect(page.bullets.contains { $0.hasPrefix("Windows you were given.") })
    #expect(page.bullets.contains { $0.hasPrefix("Friends, if another iPhone of yours has it.") })
    let steps = Self.tap("delete", on: .deleteEverything)
    #expect(steps.asked == [.deleteEverything] && steps.last == .go(.deleting))
    #expect(Self.tap("cancel", on: .deleteEverything) == [.back])
  }

  @Test func whatIsLeftIsSaidAndCanBeTriedAgain() {
    let offline = Deleting(.stillGoing, left: [.box], canStartAgain: true)
    let page = Self.page(.deleting, offline)
    #expect(page.title?.text == "Not everything is deleted yet.")
    #expect(page.bullets == ["Your box for friends’ notes, on our server"])
    #expect(page.buttons == ["Set up again", "Try again"])
    #expect(Self.tap("again", on: .deleting, offline).asked == [.tryDeletingAgain])

    let stuck = Deleting(.stillGoing, left: [.files, .keychain], canStartAgain: false)
    #expect(Self.page(.deleting, stuck).buttons == ["Try again"])
    #expect(
      Self.page(.deleting, stuck).texts.contains("You can set up again when these are gone."))
    // It's the first thing in Settings until it's done.
    var now = at(18, 20)
    now.own[.deleting] = stuck
    #expect(Settings.page(.settings, .init(), now).rowLines.first == "Not everything is deleted")
    now.own[.deleting] = Deleting(.done)
    #expect(
      Settings.page(.settings, .init(), now).rowLines.first?.hasPrefix("Locked apps") == true)
  }

  @Test func friendsOnAnotherIPhoneAreNeverClosedByTheFirstTap() {
    let elsewhere = Deleting(.heldElsewhere)
    let page = Self.page(.deleting, elsewhere)
    #expect(page.lead?.text == "Friends is on another iPhone of yours, and stays there.")
    #expect(Self.tap("close-friends", on: .deleting, elsewhere) == [.go(.closeFriends)])
    #expect(Self.page(.closeFriends).main?.kind == .delete)
    #expect(Self.tap("close", on: .closeFriends).asked == [.closeFriendsFromHere])
    for id in ["delete", "again", "set-up"] {
      #expect(!Self.tap(id, on: .deleting, elsewhere).asked.contains(.closeFriendsFromHere))
    }
  }

  @Test func whatHadToBeReadIsMarkedReadOnlyOnceTheyMoveOn() {
    for ending in [Deleting.Ending.heldElsewhere, .couldntCheck] {
      let steps = Self.tap("set-up", on: .deleting, Deleting(ending))
      #expect(steps.asked == [.understood] && steps.last == .go(.setup))
    }
    #expect(Self.tap("set-up", on: .deleting, Deleting(.done)) == [.go(.setup)])
    let unknown = Self.page(.deleting, Deleting(.couldntCheck))
    #expect(unknown.lead?.text.plain.contains("after 90 days without a visit") == true)
  }
}
