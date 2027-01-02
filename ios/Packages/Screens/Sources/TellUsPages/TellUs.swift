import Foundation
import Pages
import Promises
import Words

/// Writing to us, and the few questions we ask once. Nothing goes by itself: they read all of it, and
/// then send it from their own email.
public enum TellUs: Feature {
  public static let pages: [PageID] = [
    .tellUs, .askInvite, .askAbout, .askChange, .askTalk, .allWeGet,
  ]

  public struct State: Sendable, Equatable {
    var wrote = ""
    var locking: Locking?
    var change = ""
    var mayTalk: Bool?
  }

  enum Locking: String, Sendable, CaseIterable { case yes, sometimes, no }

  static var words: TellUsWords { TellUsWords() }
  private static var shared: SharedWords { words.shared }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight { return atNight(id, now) }
    switch id {
    case .tellUs: return tellUs(state)
    case .allWeGet: return allWeGet(state, now)
    default:
      // Asked already or not, nobody is stopped halfway by a question we may no longer begin.
      guard mayAsk(now) || state.locking != nil else { return nothingToAsk(id) }
      return ask(id, state)
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .type("words", let text): state.wrote = String(text.prefix(Numbers.longestText))
    case .type("change", let text): state.change = String(text.prefix(Numbers.longestText))
    case .tap("read"): return SentLine.all(state, nil).isEmpty ? [] : [.go(.allWeGet)]
    case .choose("locking", let id):
      guard let answer = Locking(rawValue: id) else { return [] }
      state.locking = answer
      return [answered(.askAbout, .yes), .go(.askChange)]
    case .tap("next"): return [.go(.askTalk)]
    case .choose("talk", let id):
      state.mayTalk = id == "yes"
      return [.go(.allWeGet)]
    case .tap("in-a-week"): return [.go(.askInvite)]
    case .tap("ask-me"): return [answered(.askInvite, .yes), .close]
    case .tap("no-thanks"): return [answered(.askInvite, .no), .close]
    case .tap("not-now"): return [answered(.askAbout, .notNow), .close]
    case .tap("send"): return send(state, now)
    // No email is set up on this iPhone. Their words can still go another way.
    case .failed(.openLink): return share(state, now)
    case .tap("dont"): return [.close]
    case .tap("done"): return [.close]
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    default: break
    }
    return []
  }

  private static func answered(_ page: PageID, _ answer: MessageAnswer) -> PageStep {
    .send(.answer(message: page.rawValue, answer))
  }

  private static func send(_ state: State, _ now: Snapshot) -> [PageStep] {
    let lines = SentLine.all(state, now.own[.thisApp])
    guard !lines.isEmpty else { return [] }
    let email = SentLine.email(lines, to: now.own[.thisApp]?.address)
    return email.map { [.openLink($0)] } ?? share(state, now)
  }

  private static func share(_ state: State, _ now: Snapshot) -> [PageStep] {
    let lines = SentLine.all(state, now.own[.thisApp])
    return lines.isEmpty ? [] : [.share(.report(lines.map(\.text)))]
  }

  // MARK: - Pages

  private static func tellUs(_ state: State) -> Page {
    let isBlank = SentLine.all(state, nil).isEmpty
    return Page(
      .tellUs, .list, wayOut: .close, title: words.whatToTell, lead: words.readItFirst,
      // Only here, where someone came to tell us something: it never stands between them and the app. It's
      // the same for everyone, so nothing about them shows in it.
      parts: [write("words", state.wrote), .rows([Row("in-a-week", words.inAWeek)])],
      main: PageButton("read", shared.next, .main, enabled: !isBlank))
  }

  private static func write(_ id: String, _ value: String) -> Part {
    .field(id: id, value: value, prompt: words.writeHere, spoken: false, opensTyping: true)
  }

  private static func ask(_ id: PageID, _ state: State) -> Page {
    switch id {
    case .askInvite:
      Page(
        id, .view, wayOut: .back, title: words.inAWeek, lead: words.threeQuestions,
        main: PageButton("ask-me", words.askMe, .main),
        others: [PageButton("no-thanks", shared.noThanks)])
    case .askChange:
      Page(
        id, .list, wayOut: .back, title: words.oneChange,
        parts: [write("change", state.change)],
        main: PageButton("next", shared.next, .main))
    case .askTalk:
      Page(
        id, .view, wayOut: .back, title: words.mayWeTalk, lead: words.byEmail,
        parts: [
          .choices(
            id: "talk", [Choice("yes", shared.yes), Choice("no", shared.no)],
            chosen: chosen(state.mayTalk.map { $0 ? "yes" : "no" }), many: false)
        ])
    default:
      Page(
        id, .list, wayOut: .close, title: words.stillLocking,
        parts: [
          .choices(
            id: "locking", Locking.allCases.map { Choice($0.rawValue, words.says($0)) },
            chosen: chosen(state.locking?.rawValue), many: false)
        ], others: [PageButton("not-now", shared.notNow)])
    }
  }

  private static func chosen(_ id: String?) -> Set<String> { id.map { [$0] } ?? [] }

  private static func allWeGet(_ state: State, _ now: Snapshot) -> Page {
    let about = now.own[.thisApp]
    let lines = SentLine.all(state, about)
    let isEmail = SentLine.email(lines, to: about?.address) != nil
    let subject = isEmail ? [SentLine(name: words.subject, says: words.aboutTheApp)] : []
    let rows = (subject + lines).enumerated().map { index, line in
      Row("line-\(index)", line.name, detail: line.says, end: .nothing(nil))
    }
    let notes: [Part] = [.note(isEmail ? words.andYourAddress : words.whereYouSend)]
    return Page(
      .allWeGet, .list, wayOut: .back, title: words.allWeGet,
      parts: lines.isEmpty ? [] : [.rows(rows)] + notes + [.note(words.whoReads)],
      main: lines.isEmpty ? nil : PageButton("send", words.sendIt, .main),
      others: [PageButton("dont", words.dontSend)])
  }

  private static func nothingToAsk(_ id: PageID) -> Page {
    Page(
      id, .view, wayOut: .close, title: words.nothingToAsk,
      main: PageButton("done", shared.ok, .main))
  }

  /// A page left open while the lock comes asks nothing more. What they wrote stays with it.
  private static func atNight(_ id: PageID, _ now: Snapshot) -> Page {
    let until = now.lock.isLocked ? now.lock.span?.unlock : nil
    return Page(
      id, .view, wayOut: .close,
      title: until.map { shared.appsLockedUntil(now.clock($0)) } ?? shared.tonight,
      lead: until == nil ? nil : shared.callsStillWork,
      main: PageButton("done", shared.ok, .main))
  }
}
