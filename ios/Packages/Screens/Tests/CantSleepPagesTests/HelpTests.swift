import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import CantSleepPages

@Suite struct HelpTests {
  static let canada = [
    "America/Toronto", "America/Vancouver", "America/St_Johns", "America/Regina",
  ]
  static let nunavut = [
    "America/Iqaluit", "America/Pangnirtung", "America/Resolute", "America/Rankin_Inlet",
    "America/Cambridge_Bay", "America/Coral_Harbour",
  ]
  static let states = [
    "America/New_York", "America/Los_Angeles", "Pacific/Honolulu", "America/Anchorage",
    "America/Indiana/Knox", "America/Kentucky/Monticello", "America/North_Dakota/Center",
    // Puerto Rico, the Virgin Islands, Guam, the Northern Marianas, American Samoa.
    "America/Puerto_Rico", "America/St_Thomas", "Pacific/Guam", "Pacific/Saipan",
    "Pacific/Pago_Pago",
  ]

  func buttons(_ now: Snapshot) -> [String] { HelpPage.page(now).others.map(\.label.text) }

  func tap(_ input: PageInput, on page: PageID = .help, _ now: Snapshot) -> [PageStep] {
    var state = CantSleepFlow.State()
    return CantSleepFlow.tap(input, on: page, &state, now)
  }

  /// If this fails, a number changed. Compare it with the service's own page before touching the test.
  @Test func theNumbers() {
    let numbers = HelpNumber.all.map { "\($0.place) \($0.service) \($0.number)" }
    #expect(
      numbers == [
        "canada emergency 911", "canada crisisCall 988", "canada crisisText 988",
        "nunavut emergency +18679791111", "nunavut crisisCall 988", "nunavut crisisText 988",
        "unitedStates emergency 911", "unitedStates crisisCall 988", "unitedStates crisisText 988",
      ])
    #expect(HelpNumber.helplines?.absoluteString == "https://findahelpline.com")
  }

  @Test func whereThePhoneIsDecidesWhoAnswers() throws {
    func place(_ id: String) throws -> HelpPlace {
      HelpPlace(try #require(TimeZone(identifier: id)))
    }
    for id in Self.canada { #expect(try place(id) == .canada, "\(id)") }
    for id in Self.nunavut { #expect(try place(id) == .nunavut, "\(id)") }
    for id in Self.states { #expect(try place(id) == .unitedStates, "\(id)") }
    for id in ["Europe/London", "America/Mexico_City", "America/Tijuana", "Asia/Kolkata", "GMT"] {
      #expect(try place(id) == .elsewhere, "\(id)")
    }
  }

  /// Sent with nothing locked too: a lock may begin before they've finished.
  static let opening = PageStep.send(.lock(.unlockForHelp))

  @Test(arguments: canada + states) func aPersonIsOneTapAway(zone: String) {
    let now = night(.open, zone: zone)
    #expect(
      buttons(now) == [
        "Call emergency services", "Call someone I know", "Call 9-8-8", "Text 9-8-8",
      ])
    #expect(tap(.tap("emergency"), now) == [Self.opening, .call("911")])
    #expect(tap(.tap("crisis-call"), now) == [Self.opening, .call("988")])
    #expect(tap(.tap("crisis-text"), now) == [Self.opening, .text("988")])
    #expect(tap(.tap("person"), now) == [.ask(.chooseContact)])
  }

  /// An ordinary number, so an ordinary call. Nobody hears its digits in place of what it's for.
  @Test(arguments: nunavut) func whereThereIsNo911AnotherNumberAnswers(zone: String) throws {
    let now = night(.open, zone: zone)
    #expect(
      buttons(now) == [
        "Call emergency services", "Call someone I know", "Call 9-8-8", "Text 9-8-8",
      ])
    #expect(tap(.tap("emergency"), now) == [Self.opening, .call("+18679791111")])
    #expect(tap(.tap("crisis-call"), now) == [Self.opening, .call("988")])
    #expect(tap(.tap("crisis-text"), now) == [Self.opening, .text("988")])
    let page = HelpPage.page(now)
    #expect(page.others.first?.label.voice == "Call emergency services")
    #expect(!page.words.contains { $0.contains("867") || $0.contains("911") })
  }

  @Test func ontarioKeeps911() throws {
    for id in ["America/Atikokan", "America/Toronto", "America/Rainy_River"] {
      #expect(HelpPlace(try #require(TimeZone(identifier: id))) == .canada, "\(id)")
    }
  }

  @Test func whereNoNumberWasCheckedNoneIsShown() throws {
    let now = night(.open, zone: "Europe/Paris")
    #expect(buttons(now) == ["Call someone I know", "Find a helpline"])
    #expect(!HelpPage.page(now).words.contains { $0.contains("9") })
    #expect(HelpPage.page(now).parts == [.words(HelpPage.words.inDangerWithNoButton)])
    for id in ["emergency", "crisis-call", "crisis-text"] { #expect(tap(.tap(id), now) == []) }
    let page = try #require(HelpNumber.helplines)
    #expect(tap(.tap("helpline"), now) == [Self.opening, .openLink(page)])
  }

  @Test func thePageSaysWhatToDoInDangerAndWhatIsKept() {
    let page = HelpPage.page(night())
    #expect(page.lead?.text == "If you’re in danger, call emergency services.")
    #expect(page.finePrint?.text.contains("keeps no record of this screen.") == true)
  }

  @Test func withNoButtonForItTheSentenceDoesntSoundLikeOne() {
    withKnownIssue("Which words to use where the page has no number for emergency services") {
      #expect(!HelpPage.words.inDangerWithNoButton.text.contains("call emergency services"))
    }
  }

  // MARK: - Their own person

  @Test func thePersonTheyChoseComesFirst() {
    var now = night()
    now.own.callFirst = SomeoneToCall(name: "Maya", number: "+1 416 555 0100")
    #expect(
      buttons(now) == ["Call Maya", "Call emergency services", "Call 9-8-8", "Text 9-8-8"])
    #expect(
      tap(.tap("person"), now) == [.send(.lock(.unlockForHelp)), .call("+14165550100")])
    // Nothing on any page opens the contact list again at night.
    for id in CantSleepFlow.pages {
      let page = CantSleepFlow.page(id, CantSleepFlow.State(), now)
      for input in page.taps(at: now.now) {
        #expect(!tap(input, on: id, now).contains(.ask(.chooseContact)), "\(id) \(input)")
      }
    }
  }

  @Test func aPersonWithNoNumberIsNotAButtonThatFails() {
    var now = night()
    now.own.callFirst = SomeoneToCall(name: "Maya", number: "")
    #expect(tap(.tap("person"), now) == [.ask(.chooseContact)])
  }

  @Test func aLongNameStillFits() {
    func label(_ name: String) -> String {
      HelpPage.words.call(SomeoneToCall(name: name, number: "1")).text
    }
    #expect(
      label("Maximiliana Featherstonehaugh-Cholmondeley") == "Call Maximiliana Featherstonehaugh…")
    #expect(label("Dr. Alexandra Papadopoulos-Lindqvist") == "Call Dr. Alexandra Papadopoulos-Li…")
    #expect(
      label(String(repeating: "a", count: 40)) == "Call \(String(repeating: "a", count: 29))…")
    #expect(label("") == "Call someone I know")
    #expect(label(" Maya\n") == "Call Maya")
  }

  @Test func atTheLargestTextALongNameIsCutAndSaidWhole() {
    func label(_ name: String) -> Phrase {
      HelpPage.words.call(SomeoneToCall(name: name, number: "1"))
    }
    let long = label("Maximiliana Featherstonehaugh-Cholmondeley")
    #expect(long.drawn(atLargeText: true) == "Call Maximilian…")
    #expect(long.voice == "Call Maximiliana Featherstonehaugh-Cholmondeley")
    #expect(label("Maya").drawn(atLargeText: true) == "Call Maya")
    #expect(label("Alexandria Lee").drawn(atLargeText: true) == "Call Alexandria…")
  }

  @Test func someonePickedAtNightIsCalledAndNotSaved() {
    var now = night()
    now.own.justPicked = SomeoneToCall(name: "Sam", number: "5550101")
    #expect(
      tap(.answered(.chooseContact, true), now)
        == [.send(.lock(.unlockForHelp)), .call("5550101")])
    #expect(tap(.answered(.chooseContact, false), now) == [])
    // Refused or closed, the numbers are still there.
    var state = CantSleepFlow.State()
    _ = CantSleepFlow.tap(.answered(.chooseContact, false), on: .help, &state, now)
    #expect(CantSleepFlow.page(.help, state, now) == HelpPage.page(now))
    #expect(buttons(now).contains("Call 9-8-8"))
  }

  @Test func someonePickedByDayIsKeptAndCanBeRemoved() throws {
    var now = Snapshot.standIn()
    let sam = SomeoneToCall(name: "Sam", number: "5550101")
    now.own.justPicked = sam
    let keep = PageStep.send(.own(try OwnCommand(HelpCommand.part, HelpCommand.callFirst(sam))))
    #expect(tap(.answered(.chooseContact, true), on: .someoneToCall, now) == [keep])
    let forget = PageStep.send(.own(try OwnCommand(HelpCommand.part, HelpCommand.callFirst(nil))))
    #expect(tap(.tap("remove"), on: .someoneToCall, now) == [forget])
  }

  @Test func atNightNobodyIsAskedToChooseSomeone() {
    #expect(HelpPage.someone(night()).main?.id == "help")
    #expect(HelpPage.someone(.standIn()).main?.id == "choose")
  }

  // MARK: - While apps are locked

  @Test func aLockedAppCantStandInTheWayOfAText() {
    #expect(tap(.tap("crisis-text"), night()) == [.send(.lock(.unlockForHelp)), .text("988")])
    #expect(
      tap(.tap("helpline"), night(zone: "Europe/Paris")).first == .send(.lock(.unlockForHelp)))
  }

  /// The unlock that's open ends in 30 seconds, or the lock begins then.
  @Test func anUnlockAboutToEndIsAskedForAgain() {
    let soon = night().now.addingTimeInterval(30)
    for kind in [UnlockKind.fiveMinutes, .urgent] {
      let now = night(.unlocked(kind, locksAgain: soon))
      #expect(tap(.tap("crisis-text"), now) == [.send(.lock(.unlockForHelp)), .text("988")])
      let abroad = night(.unlocked(kind, locksAgain: soon), zone: "Europe/Paris")
      #expect(tap(.tap("helpline"), abroad).first == .send(.lock(.unlockForHelp)))
    }
  }
}
