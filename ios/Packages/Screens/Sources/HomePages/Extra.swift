import Foundation
import Pages
import Promises
import SetupPages
import TrialPages
import Words

/// The one line the land has besides its list and its buttons. When several are due, the first here is
/// shown and the next waits: what the lock or the plan needs now, then what asks, then what only tells.
/// What someone can do right now is never in here, so nothing hides it but what they can do as well.
enum Extra: Int, CaseIterable {
  /// What the lock said to a tap, for a minute.
  case refusal
  case unreadablePlan
  /// Why "Lock now" isn't there, for as long as it isn't.
  case noLockNow
  case snag, question, fullWeek
  case beenOutside, test
  /// Only an offer, so whatever else is due comes first.
  case widget
  /// A view of their own, while the plan has only just been made.
  case view

  enum Need {
    /// Shown whatever the list has to give up for it.
    case now
    /// It takes the place of what's still to come, and never of what can be done already.
    case asks
    /// It takes no room from the list.
    case tells
  }

  /// The widget's line and the view's have one evening to be seen in, so they don't wait like the others
  /// that tell.
  var need: Need {
    switch self {
    case .refusal, .unreadablePlan, .noLockNow: .now
    case .snag, .question, .fullWeek, .widget, .view: .asks
    case .beenOutside, .test: .tells
    }
  }
}

/// What fits on the land at the usual text size, on the smallest iPhone too: four rows, or three over
/// one row of buttons. The view never moves for it.
struct Land {
  static let rows = 4
  static let things = 3

  /// How many of the list's things are shown, and whether the extra is. `held` is how many of them, from
  /// the first, can be done right now. `taken` is what the buttons and the warning about driving need.
  static func room(things: Int, held: Int = 0, taken: Int, extra: (rows: Int, need: Extra.Need)?)
    -> (things: Int, extra: Bool)
  {
    let free = rows - taken
    let wanted = min(things, Self.things)
    let held = min(held, wanted)
    func shown(_ room: Int) -> Int { min(wanted, max(held, room)) }
    guard let extra else { return (shown(free), false) }
    let hasRoom =
      switch extra.need {
      case .now: true
      case .asks: held + extra.rows <= free
      case .tells: wanted + extra.rows <= free
      }
    return hasRoom ? (shown(free - extra.rows), true) : (shown(free), false)
  }
}

extension Screen {
  /// The one that's due. At night only what the lock says: in bed there's nothing to do about the rest.
  func extra() -> (which: Extra, part: Part, rows: Int)? {
    let order: [Extra] = now.lock.isNight ? [.refusal, .noLockNow] : ownsUp ? [] : Extra.allCases
    for which in order {
      if let part = part(which) { return (which, part, part.rows) }
    }
    return nil
  }

  /// A drive can't wait for a better moment, so this stands over everything else on the land.
  var warning: Part? {
    now.needsDrivingWarning && !now.lock.isNight ? .warning(Snapshot.drivingWarning) : nil
  }

  /// For the few minutes it can be said, whatever else is due. A page that says the lock went wrong is
  /// only about that.
  var outside: Part? {
    isOpen && !ownsUp && now.asksIfOutside
      ? .button(button("outside", shared.imOutside, .quiet)) : nil
  }

  /// Beside the week's review the button is only on the page of its line, which has to be in sight.
  func saysOutsideOnItsPage(within rows: Int) -> Bool {
    now.facts.value(.homeQuestion, at: now.now)?.isReview == true
      && list.prefix(rows).contains { $0.id == PlanLineKind.goOutside.rawValue }
  }

  private func part(_ which: Extra) -> Part? {
    switch which {
    case .refusal: now.refusal.map { .note(words.refusal($0)) }
    case .noLockNow: whyNoLockNow.map { .note($0) }
    case .unreadablePlan: now.planState == .unreadable ? line(unreadablePlan) : nil
    case .snag: now.snagToTell == nil ? nil : line(Row("snag", shared.hitASnag))
    case .question: question.map(line)
    case .fullWeek:
      now.fullWeekToSay == nil || !isOpen ? nil : line(Row("full-week", words.aFullWeek))
    case .beenOutside: isOpen && now.hasBeenOutside ? .note(words.outsideDone) : nil
    // How far it is stands on its own page.
    case .test:
      isQuiet && now.shows(.test) ? TenDays.homeRow(now).map { line(Row($0.id, $0.name)) } : nil
    case .widget:
      isOpen && Setup.offersWidget(now) ? line(Row("add-widget", Setup.addWidget)) : nil
    case .view:
      isOpen && Setup.isJustDone(now) && now.window == .rooftops
        ? line(Row("first-window", words.chooseAnotherView)) : nil
    }
  }

  private func line(_ row: Row) -> Part { .rows([row]) }

  private var isOpen: Bool { now.lock.state == .open }
  /// Nothing to report on over a pause or a fault.
  private var isQuiet: Bool { isOpen || now.lock.state == .due }

  private var unreadablePlan: Row {
    Row("read-plan", shared.planCantBeRead, end: .button(words.tryAgain))
  }

  private var question: Row? {
    let isPaused = if case .paused = now.lock.state { !Setup.holdsLock(now) } else { false }
    guard isOpen || isPaused, let asked = now.facts.value(.homeQuestion, at: now.now),
      !(asked.isReview && now.isReviewed)
    else { return nil }
    // A line that means nothing alone goes under the name they chose.
    if asked.id == "ask-stillIll" { return Row("question", words.imIll, detail: asked.title) }
    // The coffee card says its time's reason. Every other is one line.
    return Row("question", asked.title, detail: asked.isCoffeeCard ? asked.detail : nil)
  }
}

extension Snapshot {
  /// They've been through this Sunday's, from wherever they opened it.
  fileprivate var isReviewed: Bool { facts.value(.lastReview, at: now) == eveningAhead }
}

extension Message {
  /// It's about a line of the list, and opening it puts it away.
  var isCoffeeCard: Bool { id == "coffee-card" }
  var isReview: Bool { opens == .weeklyReview }
}

extension Part {
  /// How many of the land's rows it takes. Longer words take a second line, and a reason a third.
  fileprivate var rows: Int {
    switch self {
    case .rows(let rows):
      guard let row = rows.first, row.detail == nil else { return 2 }
      switch row.end {
      case .button: return 2
      case .opens(let value?):
        return row.name.text.count + value.text.count > Numbers.oneLine ? 2 : 1
      default: return row.name.text.count > Numbers.oneLine ? 2 : 1
      }
    case .note(let words): return words.text.count > Numbers.twoSmallLines ? 2 : 1
    default: return 1
    }
  }
}
