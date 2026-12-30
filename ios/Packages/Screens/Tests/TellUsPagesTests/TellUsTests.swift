import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import BadNightPages
@testable import TellUsPages

let about = ThisApp(app: "1.0.39 (42)", iOS: "26.5", address: "us@example.com")

func moment(_ time: TimeOfDay = .init(15), _ state: LockState? = nil) -> Snapshot {
  var now = Snapshot.standIn(at: time, state: state)
  now.own[.thisApp] = about
  return now
}

/// Someone going from page to page.
struct Someone {
  var now = moment()
  var page: PageID
  var state = TellUs.State()
  var sent: [PageStep] = []

  init(_ page: PageID, _ now: Snapshot = moment()) { (self.page, self.now) = (page, now) }

  mutating func does(_ input: PageInput) {
    let steps = TellUs.tap(input, on: page, &state, now)
    for case .go(let next) in steps { page = next }
    sent += steps.filter { if case .go = $0 { false } else { true } }
  }
  var drawn: Page { TellUs.page(page, state, now) }
  var rows: [String] {
    drawn.parts.flatMap { part -> [String] in
      guard case .rows(let rows) = part else { return [] }
      return rows.map { "\($0.name.text): \($0.detail?.text ?? "")" }
    }
  }
}

@Suite struct TellUsTests {
  private func letter(_ step: PageStep?) -> (to: String, fields: [String: String])? {
    guard case .openLink(let link)? = step,
      let parts = URLComponents(url: link, resolvingAgainstBaseURL: false)
    else { return nil }
    #expect(parts.scheme == "mailto")
    let fields = (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") }
    return (parts.path, Dictionary(fields) { first, _ in first })
  }

  @Test func theWordsKeepToTheRules() {
    #expect(WordCheck.findings(in: TellUsWords.self).isEmpty)
  }

  @Test func nothingIsWrongOnAnyPage() {
    #expect(Robot(TellUs.self).faults == [])
    let moments = (Moments.all + Moments.nights).map { now -> Snapshot in
      var now = now
      now.own[.thisApp] = about
      return now
    }
    #expect(Robot(TellUs.self, at: moments, nights: []).faults == [])
  }

  @Test func whatGoesIsWhatWasShown() {
    var someone = Someone(.tellUs)
    #expect(someone.drawn.main?.enabled == false)
    someone.does(.type("words", "  Apps & games = shut?\nIt was 50% #late + odd.  "))
    someone.does(.tap("read"))
    #expect(someone.page == .allWeGet)
    let rows = someone.rows
    #expect(
      rows == [
        "Subject: About \(AppName.current)",
        "What you wrote: Apps & games = shut?\nIt was 50% #late + odd.",
        "App version: 1.0.39 (42)", "iOS version: 26.5",
      ])
    someone.does(.tap("send"))
    let letter = letter(someone.sent.last)
    #expect(someone.sent.count == 1 && letter?.to == "us@example.com")
    #expect(letter?.fields["subject"] == "About \(AppName.current)")
    #expect(letter?.fields["body"] == rows.dropFirst().joined(separator: "\n\n"))
    #expect(letter?.fields.count == 2)
  }

  /// With no email on the iPhone, and in a build with no address.
  @Test func withoutEmailItGoesByTheShareSheet() {
    var someone = Someone(.tellUs)
    someone.does(.type("words", "Hello"))
    someone.does(.tap("read"))
    let lines = Array(someone.rows.dropFirst())
    someone.does(.tap("send"))
    guard let email = someone.sent.last else { return }
    someone.does(.failed(email))
    #expect(someone.sent.last == .share(.report(lines)))

    someone.now.own[.thisApp]?.address = nil
    #expect(someone.rows == lines)
    someone.does(.tap("send"))
    #expect(someone.sent.last == .share(.report(lines)))
  }

  @Test func aWeekLater() {
    var someone = Someone(.askAbout)
    someone.does(.choose("locking", "sometimes"))
    #expect(someone.sent == [.send(.answer(message: "ask-about", .yes))])
    someone.does(.type("change", "Louder alarms"))
    someone.does(.tap("next"))
    someone.does(.choose("talk", "yes"))
    #expect(
      someone.rows.dropFirst() == [
        "Is \(AppName.current) still locking your apps?: Sometimes",
        "What’s one thing you’d change?: Louder alarms", "Can we talk to you about it?: Yes",
        "App version: 1.0.39 (42)", "iOS version: 26.5",
      ])
  }

  @Test func sayingNoSendsNothing() {
    var later = Someone(.askAbout)
    later.does(.tap("not-now"))
    #expect(later.sent == [.send(.answer(message: "ask-about", .notNow)), .close])
    var invited = Someone(.askInvite)
    invited.does(.tap("no-thanks"))
    #expect(invited.page == .tonight)
    #expect(invited.sent == [.send(.answer(message: "ask-invite", .no))])
    var reads = Someone(.tellUs)
    reads.does(.type("words", "Hello"))
    reads.does(.tap("read"))
    reads.does(.tap("dont"))
    #expect(reads.sent == [.close])
  }

  @Test func theVersionsAloneAreNoLetter() {
    var someone = Someone(.tellUs)
    someone.does(.type("words", " \n "))
    someone.does(.tap("read"))
    #expect(someone.page == .tellUs)
    someone.page = .allWeGet
    #expect(someone.rows.isEmpty && someone.drawn.main == nil)
    someone.does(.tap("send"))
    #expect(someone.sent.isEmpty)
  }

  /// A letter opens an email and nothing else: never a web address.
  @Test func onlyEverAnEmail() {
    for now in Moments.all.map({ now -> Snapshot in
      var now = now
      now.own[.thisApp] = about
      return now
    }) {
      for case .openLink(let link) in EveryPage(TellUs.self, at: now).steps {
        #expect(link.scheme == "mailto")
      }
    }
  }
}
