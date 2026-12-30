import Foundation
import Pages
import Promises
import Words

extension PageID {
  /// The bare page, after the app didn't open twice in a row, or while it can't read what it needs.
  public static let didntOpen = PageID("didnt-open")
  /// Everything a report says, before it's sent.
  public static let whatHappened = PageID("what-happened")

  /// The one card, when something goes on being wrong.
  public static let snag = PageID("snag")

  static let help = PageID("help")
}

/// When something is wrong with the app itself. The bare page is also drawn with nothing of the app's
/// look, so it's made of words and buttons alone.
public enum TroubleFlow: Feature {
  public struct State: Sendable, Equatable {}

  public static let pages: [PageID] = [.didntOpen, .whatHappened, .snag]
  private static let words = TroubleWords()
  private static var shared: SharedWords { SharedWords() }

  /// For whichever page is open while what they just asked can't be saved.
  @Sendable public static func unsaved(_ now: Snapshot) -> Phrase? {
    now.facts.value(.lockUnsaved, at: now.now) == true ? words.told(.notSaved) : nil
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    switch id {
    case .whatHappened: whatHappened(now)
    case .snag: snag(now)
    default: didntOpen(now)
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("again"): return tryAgain.map { [.send(.own($0))] } ?? []
    case .tap("urgent"): return [.send(.lock(.unlock(.urgent)))]
    case .tap("help"): return [.go(.help)]
    // They've read the card, whatever they do with the report.
    case .tap("share"): return (page == .snag ? hasHeard : []) + [.go(.whatHappened)]
    case .tap("notNow"): return hasHeard + [.back]
    case .tap("send"):
      guard let snag = now.snag else { return [] }
      let sent = PageStep.share(.report(ReportLine.all(snag, in: now.calendar).map(\.text)))
      // Also from another page or at night: a card in the morning would ask for the same report.
      return (whatACardSays(now) == nil ? [] : hasHeard) + [sent]
    case .tap("dont"): return [.back]
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    default: return []
    }
  }

  /// The same words every page's "Try again" sends.
  private static let tryAgain = try? OwnCommand("app", "tryAgain")

  /// Not told again today, whichever of them it was. A crash isn't told again at all.
  public static let heard = try? OwnCommand("trouble", "heard")
  private static var hasHeard: [PageStep] { heard.map { [.send(.own($0))] } ?? [] }

  /// Still there when they come back to the card from the report, and it counts as told.
  private static func whatACardSays(_ now: Snapshot) -> Phrase? {
    let wrong = Set(now.snag?.events.map(\.what) ?? [])
    return now.snagToTell.flatMap(words.told)
      ?? [.lost, .notSaved, .crashed].first(where: wrong.contains).flatMap(words.told)
  }

  private static func snag(_ now: Snapshot) -> Page {
    let hasReport = now.snag != nil
    return Page(
      .snag, .list, title: shared.hitASnag, lead: whatACardSays(now),
      main: hasReport
        ? PageButton("share", words.share, .main) : PageButton("notNow", words.notNow, .main),
      others: hasReport ? [PageButton("notNow", words.notNow)] : [])
  }

  /// The buttons stay where they are whatever becomes known: a thumb on its way to one must not land on
  /// another. So "It's urgent" is always there, and what's found out last is said under them.
  private static func didntOpen(_ now: Snapshot) -> Page {
    let share = PageButton("share", words.share, .link)
    return Page(
      .didntOpen, .list, title: words.happened(now.snag?.events.last?.what ?? .didntOpen),
      lead: locks(now.lock),
      parts: now.snag == nil ? [] : [.button(share)],
      main: PageButton("again", words.tryAgain, .main),
      others: [
        PageButton("urgent", shared.itsUrgent, .outline),
        PageButton("help", shared.callOrTextForHelp, .outline),
      ], finePrint: now.lock.hasNoTimerToLock ? words.mayNotLock : nil)
  }

  /// Nothing when nobody could tell.
  private static func locks(_ lock: LockStatus) -> Phrase? {
    if case .broken(.filesUnusable) = lock.state { return nil }
    return lock.isLocked ? words.locked : words.unlocked
  }

  private static func whatHappened(_ now: Snapshot) -> Page {
    let lines = now.snag.map { ReportLine.all($0, in: now.calendar) } ?? []
    let rows = lines.enumerated().map { index, line in
      Row("line-\(index)", line.name, detail: line.says, end: .nothing(nil))
    }
    return Page(
      .whatHappened, .list, wayOut: .back, title: words.allWeGet,
      parts: rows.isEmpty ? [] : [.rows(rows)],
      main: rows.isEmpty ? nil : PageButton("send", words.sendIt, .main),
      others: [PageButton("dont", words.dontSend)])
  }
}

/// One line of a report. The page and what's sent are made of the same ones.
struct ReportLine: Equatable {
  let name: Phrase
  let says: Phrase
  var text: String { "\(name.text): \(says.text)" }

  static func all(_ snag: Snag, in calendar: Calendar) -> [ReportLine] {
    let words = TroubleWords()
    let events = snag.events.flatMap { event in
      [
        ReportLine(name: words.whatHappened, says: words.happened(event.what)),
        ReportLine(name: words.howOften, says: words.times(event.times)),
      ]
        + (event.file.map { [ReportLine(name: words.file, says: Phrase($0))] } ?? [])
        + (event.error.map { [ReportLine(name: words.error, says: Phrase($0))] } ?? [])
        + (event.last.map {
          [ReportLine(name: words.lastTime, says: words.day($0, in: calendar))]
        } ?? [])
    }
    return events + [
      ReportLine(name: words.appVersion, says: Phrase(snag.app)),
      ReportLine(name: words.iOSVersion, says: Phrase(snag.iOS)),
      ReportLine(name: words.phone, says: Phrase(snag.phone)),
    ]
      + snag.frames.map { ReportLine(name: words.place, says: Phrase($0)) }
      + snag.files.map { ReportLine(name: Phrase($0.name), says: words.size($0.bytes)) }
  }
}
