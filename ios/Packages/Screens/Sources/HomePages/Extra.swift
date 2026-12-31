import Foundation
import Pages
import Promises
import SetupPages
import TrialPages
import Words

/// The one line or button the land has besides its list and its buttons. When several are due, the
/// first here is shown and the next waits: safety, then what needs an answer, then what only tells.
enum Extra: Int, CaseIterable, Comparable {
  case driving
  /// What the lock said to a tap, for a minute, or why its button isn't there.
  case refusal
  case unreadablePlan, snag, question, fullWeek, outside
  case beenOutside, test, daytime

  static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

  /// It only tells, so it takes no room from the list.
  var waitsForRoom: Bool { self >= .beenOutside }
}

/// What fits on the land at the usual text size, on the smallest iPhone too: four rows, or three over
/// one row of buttons. The view never moves for it. The list gives up its last things for what matters
/// more, and what only tells waits until there's room.
struct Land {
  static let rows = 4
  static let things = 3

  /// How many of the list's things are shown, and whether the extra is.
  static func room(things: Int, buttons: Bool, extra: Int?, waits: Bool) -> (
    things: Int, extra: Bool
  ) {
    let free = rows - (buttons ? 1 : 0)
    let wanted = min(things, Self.things)
    guard let extra else { return (min(wanted, free), false) }
    if waits, wanted + extra > free { return (min(wanted, free), false) }
    return (min(wanted, max(0, free - extra)), true)
  }
}

extension Screen {
  /// The one that's due. At night only what the lock said to a tap: in bed there's nothing to do about
  /// the rest.
  func extra() -> (which: Extra, part: Part, rows: Int)? {
    let order =
      now.lock.isNight
      ? [.refusal] : ownsUp ? [.driving] : Extra.allCases.filter { !$0.waitsForRoom } + told
    for which in order {
      if let part = part(which) { return (which, part, part.rows) }
    }
    return nil
  }

  /// What only tells, in the order they gave their own.
  private var told: [Extra] {
    let own = (now.own[.homeOrder] ?? HomeOrder()).order.compactMap { part -> Extra? in
      switch part {
      case .test: now.shows(part) ? .test : nil
      case .daytimeLock: now.shows(part) ? .daytime : nil
      // The list and the big number have these.
      case .lastNight, .tasks, .thisWeek: nil
      }
    }
    return [.beenOutside] + own
  }

  private func part(_ which: Extra) -> Part? {
    switch which {
    case .driving: now.needsDrivingWarning ? .warning(Snapshot.drivingWarning) : nil
    case .refusal: (now.refusal.map(words.refusal) ?? whyNoLockNow).map { .note($0) }
    case .unreadablePlan: now.planState == .unreadable ? line(unreadablePlan) : nil
    case .snag: now.snagToTell == nil ? nil : line(Row("snag", shared.hitASnag))
    case .question: question.map(line)
    case .fullWeek:
      now.fullWeekToSay == nil || !isOpen ? nil : line(Row("full-week", words.aFullWeek))
    case .outside:
      isOpen && now.asksIfOutside ? .button(button("outside", words.imOutside, .outline)) : nil
    case .beenOutside: isOpen && now.hasBeenOutside ? .note(words.outsideDone) : nil
    // How far it is stands on its own page.
    case .test: isQuiet ? TenDays.homeRow(now).map { line(Row($0.id, $0.name)) } : nil
    case .daytime: isQuiet && now.lock.outlook.willLock ? daytimeLock.map(line) : nil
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
    guard isOpen || isPaused, let asked = now.facts.value(.homeQuestion, at: now.now)
    else { return nil }
    // A line that means nothing alone goes under the name they chose.
    if asked.id == "ask-stillIll" { return Row("question", words.imIll, detail: asked.title) }
    // The coffee card says its time's reason. Every other is one line.
    return Row("question", asked.title, detail: asked.isCoffeeCard ? asked.detail : nil)
  }

  /// A daytime lock that's on, for someone who asked to see it here.
  private var daytimeLock: Row? {
    guard let lock = now.daytime.first(where: \.on) else { return nil }
    let hours = words.hours(
      Format.range(lock.from, lock.to), weekdays: lock.weekdays, in: now.calendar)
    return Row("daytime", words.lockNamed(lock.name), end: .opens(hours))
  }
}

extension Message {
  /// It's about a line of the list, and opening it puts it away.
  var isCoffeeCard: Bool { id == "coffee-card" }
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
