import Foundation
import Messages
import Pages
import Promises
import StandIns
import Testing

@testable import SettingsPages

@Suite struct PageTests {
  // MARK: Settings

  @Test func theTabIsThePicture() {
    var now = at(20, 30)
    now.daytime = [
      DaytimeLock(
        id: UUID(), name: "Study", weekdays: [2, 3, 4, 5, 6], from: TimeOfDay(9), to: TimeOfDay(17))
    ]
    let page = Settings.page(.settings, .init(), now)
    #expect(page.title?.text == "Settings" && page.tab == .settings)
    #expect(
      page.rowLines == [
        "Locked apps / Night, Study", "Sleep times / 11:40 pm to 7:00 am", "Free time / 9:30 pm",
        "Something’s changed", "Just the lock / Lock my apps, nothing else", "Pause Dusk",
        "Window / Rooftops", "Friends and goodnights",
        "Edit Tonight", "Notifications and questions", "Help with sleep",
        "What Dusk can use", "What Dusk has worked out", "About Dusk",
      ])
  }

  @Test func theFreeTimeQuestionCanBeTurnedBackOn() {
    var now = at(20, 30)
    var state = Switches.State()
    #expect(!Switches.page(.notifications, state, now).rowLines.contains { $0.hasPrefix("Ask if") })
    now.asksAboutFreeTime = false
    let rows = Switches.page(.notifications, state, now).rowLines
    #expect(rows.contains("Ask if free time was well spent / -"))
    let steps = Switches.tap(
      .toggle("ask-free-time", true), on: .notifications, &state, now)
    #expect(steps == [.send(.evening(.askAboutFreeTime(true)))])
  }

  // MARK: What it can use

  static func canUse(_ allowed: [SystemQuestion: Bool], _ now: Snapshot = at(20, 30)) -> [String] {
    var now = now
    now.allowed.merge(allowed) { $1 }
    return Settings.page(.canUse, .init(), now).rowLines
  }

  @Test func permissionsAreThePicture() {
    let rows = Self.canUse(
      [.screenTime: true, .notifications: false, .calendar: false, .location: false],
      at(20, 30).withAlarm)
    #expect(
      rows == [
        "Screen Time / On. Locks your apps",
        "Apple Health / 28 nights found. Sets your usual sleep times",
        "Notifications / Off. You won’t hear if a lock fails",
        "Alarms / On. Wakes you at 7:00 am", "Calendar / Off. No offers for early starts",
        "Location / Off. Locks work anywhere",
      ])
  }

  /// Nothing looks for early starts yet, so the calendar is only said to do what it does.
  @Test func theCalendarIsSaidToDoWhatItDoes() {
    var now = at(20, 30)
    now.own.hideInSettings([.earlyStarts])
    #expect(
      Self.canUse([.calendar: true], now)
        .contains("Calendar / On. Counts your work hours. It never reads the titles"))
    #expect(
      Self.canUse([.calendar: false], now)
        .contains("Calendar / Off. Your work hours aren’t counted"))
  }

  @Test func whatIPhoneHasntAnsweredIsNeverCalledOnOrOff() {
    for row in Self.canUse([:]) { #expect(!row.contains("On.") && !row.contains("Off.")) }
    // Whether reading Apple Health was refused can't be known, whatever the app was told.
    for answer in [true, false] {
      let row = Self.canUse([.health: answer], at(20, 30, People.typedTimes))[1]
      #expect(row == "Apple Health / Nothing found. You can type your sleep times")
    }
  }

  @Test func eachOpensIPhonesSettingsOnceItHasAsked() {
    var state = Settings.State()
    var now = at(20, 30)
    #expect(Settings.tap(.tap("calendar"), on: .canUse, &state, now) == [.ask(.calendar)])
    now.allowed[.calendar] = false
    #expect(Settings.tap(.tap("calendar"), on: .canUse, &state, now) == [.ask(.systemSettings)])
  }

  @Test func atNightIPhoneAsksNothingNew() {
    var state = Settings.State()
    var now = locked()
    now.allowed = [.notifications: false]
    #expect(Settings.tap(.tap("calendar"), on: .canUse, &state, now) == [])
    let opens = Settings.page(.canUse, state, now).rows.filter { $0.end == .opens(nil) }
    #expect(opens.map(\.id) == ["notifications"])
    #expect(
      Settings.tap(.tap("notifications"), on: .canUse, &state, now) == [.ask(.systemSettings)])
  }

  // MARK: Notifications and questions

  @Test func switchesAreThePictureAndTheRestOfThem() {
    let rows = Switches.page(.notifications, .init(), at(20, 30)).rowLines
    #expect(
      rows == [
        "Reminder before the lock / 11:00 pm / +", "Weekly review / Sundays / +",
        "Questions about your time / Up to 3 a week / +",
        "Suggested times / When your sleep changes / +",
        "Cards / One a day on Tonight / +",
        "Lines from your plan / Such as when to dim the lights / +",
        "Notes from friends / No sound after your apps lock / +",
        "Friends can tell you to go to bed / Only friends you allow / +",
        "Can we ask you about Dusk? / One question, once / +",
      ])
  }

  /// Every switch the messages know, and none for the lock's own faults.
  @Test func everySwitchTheMessagesHaveIsHere() {
    let theirs = Recipe.OffSwitch.allCases.filter { $0 != .onlyiPhone }.map(\.rawValue)
    #expect(Set(theirs) == Set(MessageSwitch.allCases.map(\.rawValue)))
  }

  @Test func aSwitchSaysWhichOneAndWhichWay() {
    var state = Switches.State()
    var now = at(20, 30)
    #expect(
      Switches.tap(.toggle("cards", false), on: .notifications, &state, now)
        == [.send(.turn(message: "cards", on: false))])
    now.own[.switchedOff] = ["cards"]
    #expect(
      Switches.page(.notifications, .init(), now).rowLines
        .contains("Cards / One a day on Tonight / -"))
  }

  /// Our server and iCloud are two places. The switch sits under the line about the first and says it's
  /// the second.
  @Test func theICloudCopyIsBesideTheLineAboutOurServer() {
    var state = Settings.State()
    var now = at(20, 30)
    let server =
      "Notes to friends pass through our server. It can’t read them, and nothing else goes there."
    let opens = "Each one opens iPhone’s own settings."
    let without = Settings.page(.canUse, state, now)
    #expect(without.texts == [server, opens])
    #expect(!without.rows.contains { $0.id == "copy" })

    now.own[.nightsCopied] = true
    let page = Settings.page(.canUse, state, now)
    #expect(page.texts == [opens, server])
    #expect(
      page.rowLines.last
        == "Copy of your nights in iCloud / Apple keeps it, not our server. Off erases it / +")
    guard case .rows(let last) = page.parts.last else {
      Issue.record("the switch isn't last")
      return
    }
    #expect(last.map(\.id) == ["copy"])
    #expect(
      Settings.tap(.toggle("copy", false), on: .canUse, &state, now).asked == [.copyNights(false)])
  }

  // MARK: Edit home screen

  @Test func theHomeScreenIsArrangedAndSavedOnce() {
    var now = at(20, 30)
    now.daytime = [
      DaytimeLock(
        id: UUID(), name: "Study", weekdays: [2, 3, 4, 5, 6], from: TimeOfDay(9), to: TimeOfDay(17))
    ]
    var state = Switches.State()
    #expect(
      Switches.page(.editHome, state, now).rowLines == [
        "Tonight’s times / Always shown", "Last night / Needs Apple Health / +", "This week / +",
        "10-day test / Shown while a test is running / +", "Tomorrow’s tasks / +",
        "Study lock / Weekdays, 9:00 am to 5:00 pm / -",
      ])
    // The two that stay put are still as tall as the rest, with their names under the others'.
    let marks = Switches.page(.editHome, state, now).parts.flatMap { part -> [Row.Mark?] in
      if case .rows(let rows) = part { rows.map(\.mark) } else { [] }
    }
    #expect(marks == [.fixed, .fixed, .handle, .handle, .handle, .handle])
    #expect(Switches.tap(.toggle("thisWeek", false), on: .editHome, &state, now) == [])
    #expect(Switches.tap(.move("tasks", to: 0), on: .editHome, &state, now) == [])
    let steps = Switches.tap(.tap("save"), on: .editHome, &state, now)
    let order = HomeOrder(
      order: [.lastNight, .tasks, .thisWeek, .test, .daytimeLock],
      hidden: [.thisWeek, .daytimeLock])
    #expect(steps.asked == [.home(order)] && steps.last == .close)
    var own = OwnState()
    for case .send(.own(let command)) in steps {
      let kept = own.keepSettings(command)
      #expect(kept)
    }
    #expect(own[.homeOrder] == order)
  }

  @Test func anOrderFromAnotherVersionKeepsWhatItKnows() throws {
    let saved = #"{"order":["tasks","somethingNew"],"hidden":["thisWeek","old"]}"#
    let order = try JSONDecoder().decode(HomeOrder.self, from: Data(saved.utf8))
    #expect(order.order == [.tasks, .lastNight, .thisWeek, .test, .daytimeLock])
    #expect(order.hidden == [.thisWeek])
  }

  @Test func atNightThereAreNoSwitches() {
    for id in [PageID.notifications, .editHome] {
      let page = Switches.page(id, .init(), locked())
      #expect(page.lead?.text == "You can change this when your apps unlock.")
      #expect(!page.rows.contains { if case .toggle = $0.end { true } else { false } })
      #expect(page.main == nil)
    }
  }

  // MARK: About

  @Test func aboutIsThePictureAndEveryRowGoesSomewhere() {
    var now = at(20, 30)
    now.own[.version] = "2.0"
    now.own[.sharesWindows] = true
    now.own[.privacyPage] = URL(string: "https://example.invalid/privacy/")
    now.own[.termsPage] = URL(string: "https://example.invalid/terms/")
    let page = About.page(.about, .init(), now)
    #expect(
      page.rowLines == [
        "Something isn’t working", "Send Dusk to someone", "How Dusk makes money",
        "Where our facts come from", "Privacy policy", "Terms", "Restore purchase",
        "Version / 2.0",
      ])
    var state = About.State()
    for row in page.rows.dropLast() {
      #expect(!About.tap(.tap(row.id), on: .about, &state, now).isEmpty, "\(row.id)")
    }
    #expect(
      About.tap(.tap("send"), on: .about, &state, now) == [.share(.window(.rooftops, film: false))])
  }

  /// Neither is there before it's published, and each opens its own page then.
  @Test func privacyAndTermsOpenWhatsPublished() throws {
    var state = About.State()
    var now = at(20, 30)
    func has(_ id: String) -> Bool {
      About.page(.about, .init(), now).rows.contains { $0.id == id }
    }
    #expect(!has("privacy") && !has("terms"))
    #expect(About.tap(.tap("privacy"), on: .about, &state, now) == [])
    let privacy = try #require(URL(string: "https://example.invalid/privacy/"))
    let terms = try #require(URL(string: "https://example.invalid/terms/"))
    now.own[.privacyPage] = privacy
    #expect(has("privacy") && !has("terms"))
    now.own[.termsPage] = terms
    #expect(has("terms"))
    #expect(About.tap(.tap("privacy"), on: .about, &state, now) == [.openLink(privacy)])
    #expect(About.tap(.tap("terms"), on: .about, &state, now) == [.openLink(terms)])
  }

  @Test func moneyIsThePictureAndNothingIsSoldAtNight() {
    let page = About.page(.money, .init(), at(20, 30))
    #expect(
      page.lead?.text
        == "Dusk is free, with no subscription. Whatever’s free today stays free.")
    #expect(
      page.texts == [
        "What we sell", "Other windows, such as a lake or a night train. You pay once for each.",
        "What we don’t sell",
        "Your nights. They stay on your iPhone unless you choose to send them to us. "
          + "There are no ads.",
      ])
    #expect(page.buttons == ["See the windows"])
    #expect(About.page(.money, .init(), locked()).buttons == [])
    #expect(!About.page(.about, .init(), locked()).rows.contains { $0.id == "restore" })
  }
}

/// The one mode that only locks can be chosen from Settings, until it's the mode they're on.
@Test func settingsOffersJustTheLock() {
  var now = at(20, 30)
  func row() -> Bool {
    Settings.page(.settings, .init(), now).parts.contains {
      if case .rows(let rows) = $0 { rows.contains { $0.id == "just-lock" } } else { false }
    }
  }
  #expect(row())
  var state = Settings.State()
  #expect(
    Settings.tap(.tap("just-lock"), on: .settings, &state, now) == [.go(.justTheLock)])
  now.situation.insert(.justTheLock)
  #expect(!row())
}

struct SendTests {
  @Test func aPictureThatCantBeMadeIsSaid() {
    var now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
    now.own[.sharesWindows] = true
    var state = About.State()
    let failed = PageStep.share(.window(now.window, film: false))
    _ = About.tap(.failed(failed), on: .about, &state, now)
    #expect(
      About.page(.about, state, now).parts
        .contains(.note(Phrase("This iPhone is full, so nothing was saved."))))
  }
}
