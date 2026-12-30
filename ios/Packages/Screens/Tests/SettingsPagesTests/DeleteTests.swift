import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import SettingsPages

@Suite struct DeleteTests {
  static func page(_ id: PageID, _ how: Deletion? = nil, _ deleting: Deleting? = nil) -> Page {
    var now = at(18, 20)
    (now.deletion, now.own[.deleting]) = (how, deleting)
    return DeleteAll.page(id, .init(), now)
  }

  static func tap(_ id: String, on page: PageID, _ how: Deletion? = nil) -> [PageStep] {
    var now = at(18, 20)
    now.deletion = how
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
    #expect(steps == [.send(.lock(.deleteEverything)), .go(.deleting)])
    #expect(Self.tap("cancel", on: .deleteEverything) == [.back])
  }

  /// The app can take away only what it may touch, so what it may touch decides what's said.
  @Test func remindersGoOnlyWhileTheAppMayUseThem() {
    func said(_ allowed: Bool?, _ page: PageID, _ how: Deletion? = nil) -> String {
      var now = at(18, 20)
      (now.allowed[.reminders], now.deletion) = (allowed, how)
      return DeleteAll.page(page, .init(), now).bullets.joined(separator: "\n")
    }
    let goes = "Tomorrow’s tasks, and the reminders made for them."
    let cannot = "any reminders made for your tasks, because Reminders is off for Dusk."
    #expect(said(true, .deleteEverything).contains(goes))
    #expect(
      said(true, .deleteEverything).contains("A task from an earlier day may still be there."))
    #expect(!said(true, .deleteEverything).contains(cannot))
    #expect(!said(false, .deleteEverything).contains(goes))
    #expect(said(false, .deleteEverything).contains(cannot))
    #expect(said(false, .deleting, .done).contains(cannot))
    #expect(
      !said(nil, .deleteEverything).contains(goes) && !said(nil, .deleteEverything).contains(cannot)
    )
  }

  /// What the app's start takes for "Try again" on any page.
  static let readAgain: [PageStep] =
    (try? OwnCommand("app", "tryAgain")).map { [.send(.own($0))] } ?? []

  /// Deleting opens a lock, so it waits for the morning. What goes and stays can still be read.
  @Test func duringALockNothingIsDeleted() {
    let night = locked()
    let page = DeleteAll.page(.deleteEverything, .init(), night)
    #expect(page.lead?.text == "You can delete this when your apps unlock.")
    #expect(page.buttons == [] && page.wayOut == .back)
    #expect(page.bullets == Self.page(.deleteEverything).bullets)
    #expect(WorkedOut.page(.workedOut, .init(), night).buttons == [])
    // Not even from a page that was drawn before the lock came on.
    var state = DeleteAll.State()
    #expect(DeleteAll.tap(.tap("delete"), on: .deleteEverything, &state, night) == [])
    var one = WorkedOut.State()
    _ = WorkedOut.tap(.tap(KnownRow.asleep.id), on: .workedOut, &one, night)
    #expect(WorkedOut.page(.known, one, night).others == [])
    #expect(WorkedOut.tap(.tap("delete"), on: .known, &one, night) == [])
  }

  @Test func whatIsLeftIsSaidAndCanBeTriedAgain() {
    let offline = Deleting(left: [.box], canStartAgain: true)
    let page = Self.page(.deleting, .stillGoing, offline)
    #expect(page.title?.text == "Not everything is deleted yet.")
    #expect(page.bullets == ["Your box for friends’ notes, on our server"])
    #expect(page.buttons == ["Set up again", "Try again"])
    #expect(Self.tap("again", on: .deleting, .stillGoing) == Self.readAgain)

    let stuck = Deleting(left: [.files, .keychain], canStartAgain: false)
    #expect(Self.page(.deleting, .stillGoing, stuck).buttons == ["Try again"])
    #expect(
      Self.page(.deleting, .stillGoing, stuck).texts.contains(
        "You can set up again when these are gone."))
    // It's the first thing in Settings until it's done.
    var now = at(18, 20)
    now.deletion = .stillGoing
    #expect(Settings.page(.settings, .init(), now).rowLines.first == "Not everything is deleted")
    now.deletion = .done
    #expect(
      Settings.page(.settings, .init(), now).rowLines.first?.hasPrefix("Locked apps") == true)
  }

  /// Told only that something is left, it doesn't offer to start over or name what it can't.
  @Test func whatIsLeftMayNotBeKnownYet() {
    let page = Self.page(.deleting, .stillGoing)
    #expect(page.buttons == ["Try again"] && page.wayOut == .close)
    #expect(page.texts == [] && page.bullets == [])
  }

  @Test func aFullIPhoneSaysThatNothingIsGoneAndStartsAgain() {
    let page = Self.page(.deleting, .notBegun)
    #expect(page.title?.text == "Nothing was deleted.")
    #expect(page.lead?.text == "This iPhone is full. Make some room, then try again.")
    #expect(page.buttons == ["Try again"] && page.wayOut == .close)
    #expect(Self.tap("again", on: .deleting, .notBegun) == [.send(.lock(.deleteEverything))])
    var night = locked()
    night.deletion = .notBegun
    var state = DeleteAll.State()
    #expect(DeleteAll.page(.deleting, state, night).buttons == [])
    #expect(DeleteAll.tap(.tap("again"), on: .deleting, &state, night) == [])
    #expect(Settings.page(.settings, .init(), night).rowLines.first == "Nothing was deleted")
  }

  @Test func friendsOnAnotherIPhoneAreSaidToStayThere() {
    let page = Self.page(.deleting, .heldElsewhere)
    #expect(page.lead?.text == "Friends is on another iPhone of yours, and stays there.")
    #expect(page.texts.first?.contains("delete everything on that iPhone") == true)
    #expect(page.texts.first?.contains("after 90 days without a visit") == true)
    #expect(page.buttons == ["Set up again"])
  }

  @Test func whatHadToBeReadIsMarkedReadOnlyOnceTheyMoveOn() {
    for ending in [Deletion.heldElsewhere, .couldntCheck] {
      let steps = Self.tap("set-up", on: .deleting, ending)
      #expect(steps.asked == [.understood] && steps.last == .go(.setup))
    }
    #expect(Self.tap("set-up", on: .deleting, .done) == [.go(.setup)])
    let unknown = Self.page(.deleting, .couldntCheck)
    #expect(unknown.lead?.text.plain.contains("after 90 days without a visit") == true)
  }
}
