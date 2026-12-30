import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import TroublePages

@Suite struct TroubleFlowTests {
  private let snag = Snag(
    app: "1.0.39 (42)", iOS: "26.5", phone: "iPhone18,1",
    events: [.init(.didntOpen, times: 2, last: Date(timeIntervalSince1970: 1_798_140_000))])

  private func moment(_ state: LockState, noTimer: Bool = false) -> Snapshot {
    var now = Snapshot.standIn(People.nightOwl, at: TimeOfDay(1, 14), state: state)
    now.lock = LockStatus(
      state, span: nil, apps: 0, unlocksLeft: nil, version: 0, hasNoTimerToLock: noTimer)
    now.snag = snag
    return now
  }
  private func page(_ now: Snapshot, _ id: PageID = .didntOpen) -> Page {
    TroubleFlow.page(id, .init(), now)
  }
  private func tap(_ id: String, on page: PageID = .didntOpen, _ now: Snapshot) -> [PageStep] {
    var state = TroubleFlow.State()
    return TroubleFlow.tap(.tap(id), on: page, &state, now)
  }
  @Test func theWordsKeepToTheRules() {
    #expect(WordCheck.findings(in: TroubleWords.self).isEmpty)
  }

  /// With something to tell, at every moment, and with nothing.
  @Test func nothingIsWrongOnEitherPage() {
    let moments = (Moments.all + Moments.nights).map { now -> Snapshot in
      var now = now
      now.snag = snag
      return now
    }
    #expect(Robot(TroubleFlow.self, at: moments, nights: []).faults == [])
    #expect(Robot(TroubleFlow.self).faults == [])
  }

  private var everyLock: [Snapshot] {
    let later = Date(timeIntervalSince1970: 1_798_140_300)
    let opened = LockState.unlocked(.urgent, locksAgain: later)
    return [
      moment(.locked(Locked(since: .distantPast))), moment(.open), moment(.broken(.filesUnusable)),
      moment(opened), moment(opened, noTimer: true),
    ]
  }

  /// Nobody could tell, so it says nothing of it: never "unlocked".
  @Test func itSaysWhatIPhoneSaid() {
    #expect(
      everyLock.map { page($0).lead?.text } == [
        "Your apps are locked.", "Your apps are unlocked.", nil, "Your apps are unlocked.",
        "Your apps are unlocked.",
      ])
    #expect(
      everyLock.map { page($0).finePrint?.text }
        == [nil, nil, nil, nil, "They may not lock again tonight."])
  }

  /// Everything else on it is the same page.
  @Test func itSaysWhatsWrong() {
    var now = moment(.open)
    now.snag?.events = [.init(.cantRead, times: 1, last: nil)]
    #expect(page(now).title?.text == "\(AppName.current) can’t open your plan yet")
    #expect(page(moment(.open)).title?.text == "\(AppName.current) didn’t open properly")
  }

  /// "It's urgent" opens apps, and a second tap in the same place is still "It's urgent".
  @Test func noButtonEverMoves() {
    for now in everyLock {
      let page = page(now)
      #expect(page.main?.label.text == "Try again")
      #expect(page.others.map(\.label.text) == ["It’s urgent", "Call or text for help"])
      #expect(page.parts.count == 1)
    }
    #expect(tap("urgent", moment(.open)) == [.send(.lock(.unlock(.urgent)))])
  }

  private func told(_ what: Snag.What) -> Snapshot {
    var now = moment(.open)
    now.snag?.events = [
      .init(what, times: 3, last: nil, file: "plan.json", error: "NSPOSIXErrorDomain 28")
    ]
    now.snag?.files = [.init(name: "plan.json", bytes: 5_000)]
    now.snag?.frames = ["Toll + 81240"]
    now.snagToTell = what
    return now
  }

  @Test func theCardSaysOneCalmThing() {
    let says: [(Snag.What, String)] = [
      (.notSaved, "Your last change isn’t saved yet. We’ll keep trying."),
      (.lost, "Something you saved can’t be read any more."),
      (.crashed, "\(AppName.current) closed by itself more than once."),
    ]
    for (what, line) in says {
      let page = page(told(what), .snag)
      #expect(page.title?.text == "\(AppName.current) hit a snag" && page.lead?.text == line)
      #expect(page.main?.label.text == "Share what happened")
      #expect(page.others.map(\.label.text) == ["Not now"])
    }
    #expect(tap("share", on: .snag, told(.lost)).last == .go(.whatHappened))
  }

  /// Read or shared, it isn't told again that day, and a crash never.
  @Test func closingItAndSharingItBothCount() throws {
    let heard = PageStep.send(.own(try #require(TroubleFlow.heard)))
    #expect(tap("notNow", on: .snag, told(.lost)) == [heard, .back])
    #expect(tap("send", on: .whatHappened, told(.lost)).first == heard)
    // Sharing opens the report. That they go no further with it changes nothing.
    #expect(tap("share", on: .snag, told(.crashed)) == [heard, .go(.whatHappened)])
    // The card still says why it's there when they come back to it.
    var back = told(.crashed)
    back.snagToTell = nil
    #expect(page(back, .snag).lead == page(told(.crashed), .snag).lead)
    #expect(tap("send", on: .whatHappened, back).first == heard)
    // From the bare page there was no card.
    #expect(!tap("send", on: .whatHappened, moment(.open)).contains(heard))
  }

  @Test func theReportHasTheFileItsErrorAndTheSizes() {
    guard case .rows(let rows)? = page(told(.notSaved), .whatHappened).parts.first else {
      Issue.record("no rows")
      return
    }
    let shown = rows.map { "\($0.name.text): \($0.detail?.text ?? "")" }
    for line in [
      "What happened: A change isn’t saved", "File: plan.json", "Error: NSPOSIXErrorDomain 28",
      "Where it stopped: Toll + 81240", "plan.json: 5 KB",
    ] { #expect(shown.contains(line), "\(line)") }
  }

  @Test func whatsSentIsWhatWasShown() {
    let now = moment(.open)
    guard case .rows(let rows)? = page(now, .whatHappened).parts.first else {
      Issue.record("no rows")
      return
    }
    let shown = rows.map { "\($0.name.text): \($0.detail?.text ?? "")" }
    #expect(tap("send", on: .whatHappened, now) == [.share(.report(shown))])
    #expect(
      shown == [
        "What happened: \(AppName.current) didn’t open properly", "How often: 2\u{a0}times",
        "Last time: December\u{a0}24", "App version: 1.0.39 (42)", "iOS version: 26.5",
        "Kind of iPhone: iPhone18,1",
      ])
  }

  @Test func withNothingToTellNothingCanBeSent() {
    var now = moment(.open)
    now.snag = nil
    #expect(page(now, .whatHappened).main == nil && tap("send", on: .whatHappened, now) == [])
    #expect(!page(now).parts.contains { if case .button = $0 { true } else { false } })
  }
}
