import Foundation
import Promises
import Words

/// The questions about the plan, one to a page. Nothing is asked after the lock, or of someone whose
/// answer couldn't change anything.
public enum Questions: Feature {
  public static let pages: [PageID] = [
    .askCoffee, .askWakes, .askOutside, .askLeaving, .leavingWeekdays, .leavingWeekends, .askAsFar,
    .askKept, .offer, .askLeaveOpen, .askFewerNights, .moreOrSteadier,
  ]

  public struct State: Equatable, Sendable {
    var leaving: LeavingKept
    var wheel: TimeOfDay?
    /// The offer this page was opened on: the only one a tap on it may answer. One that took its
    /// place is shown, and a tap on it closes the page.
    var offer: UUID?
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State {
    State(leaving: now.own[.leaving] ?? LeavingKept(), offer: said(now)?.offer)
  }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = QuestionWords()
    guard mayAsk(id, now) else { return quiet(id, words) }
    switch id {
    case .moreOrSteadier:
      return question(
        id, words.moreOrSteadier, words.changesPlan,
        [Choice("more", words.moreSleep), Choice("steadier", words.steadierSleep)], words)
    case .askCoffee:
      return question(
        id, words.coffee, words.changesPlan, words.coffeeAnswers.map { Choice($0.0, $0.1) }, words)
    case .askWakes:
      return question(
        id, words.wakes, words.changesPlan, words.wakeAnswers.map { Choice($0.0, $0.1) }, words)
    case .askOutside:
      return question(
        id, words.outside, words.changesPlan,
        [Choice("yes", words.shared.yes), Choice("no", words.shared.no)], words)
    case .askLeaving: return leaving(state, words)
    case .askLeaveOpen: return leaveOpen(now, words)
    case .askFewerNights: return fewerNights(now, words)
    case .leavingWeekdays, .leavingWeekends: return wheel(id, state, now, words)
    case .askAsFar:
      return Page(
        id, .above, wayOut: .close, title: words.asFar, lead: words.stopsHere,
        main: PageButton("wake-up", words.chooseWakeUp, .main),
        others: [PageButton("keep", words.keepItAsItIs, .outline)])
    case .askKept:
      return Page(
        id, .above, wayOut: .close, title: words.keptEightWeeks, lead: words.isItHelping,
        main: PageButton("monthly", words.monthly, .main),
        others: [
          PageButton("sundays", words.everySunday, .outline),
          PageButton("not-really", words.notReally, .outline),
        ])
    default: return offer(now, words)
    }
  }

  /// The answer only counts where the plan would use it.
  private static func mayAsk(_ id: PageID, _ now: Snapshot) -> Bool {
    guard !now.lock.isNight, let plan = now.plan else { return false }
    let careful = now.situation.contains(.healthCaution)
    // Not there, and not because something else keeps it out.
    let unasked = { (kind: PlanLineKind) in
      plan.line(kind) == nil
        && plan.leftOut.first { $0.kind == kind }.map(\.why) ?? .notAsked
          == .notAsked
    }
    switch id {
    case .askCoffee: return unasked(.lastCoffee)
    // On just the lock there are no alarms to ask about.
    case .askWakes: return unasked(.alarm) && !now.situation.contains(.justTheLock)
    case .askOutside: return plan.line(.goOutside) != nil
    case .moreOrSteadier:
      return !careful && now.facts.value(.healthAnswer, at: now.now) == .clear
        && now.situation.isDisjoint(with: [.justTheLock, .troubleSleeping])
    // These two say something has happened, so only the plan's asking shows them.
    case .askAsFar, .askKept:
      let question: PlanQuestion = id == .askAsFar ? .asFarAsItGoes : .keptEightWeeks
      return !careful && now.situation.isDisjoint(with: [.justTheLock, .troubleSleeping])
        && now.facts.value(.planAsks, at: now.now)?.contains(question) == true
    case .offer:
      // Someone careful is offered no change of times, not even back to a later one.
      return !careful && now.offer != nil && said(now) != nil
    case .askLeaveOpen: return now.facts.value(.leaveOpen, at: now.now) != nil
    case .askFewerNights:
      return !careful && now.facts.value(.fewerNights, at: now.now)?.late.isEmpty == false
    default: return true
    }
  }

  static func isLateEvent(_ now: Snapshot) -> Bool {
    if case .lateEvent = now.offer?.change { true } else { false }
  }

  private static func said(_ now: Snapshot) -> OfferSaid? {
    now.facts.value(.offerSaid, at: now.now).flatMap { $0.offer == now.offer?.id ? $0 : nil }
  }

  static func quiet(_ id: PageID, _ words: QuestionWords) -> Page {
    Page(id, .list, wayOut: .close, title: words.nothingToAsk)
  }

  private static func question(
    _ id: PageID, _ title: Phrase, _ lead: Phrase, _ answers: [Choice], _ words: QuestionWords
  ) -> Page {
    Page(
      id, .above, wayOut: .close, title: title, lead: lead,
      parts: [.choices(id: "answer", answers, chosen: [], many: false)],
      others: [PageButton("not-now", words.shared.notNow)])
  }

  private static func leaving(_ state: State, _ words: QuestionWords) -> Page {
    func row(_ id: String, _ name: Phrase, _ time: TimeOfDay?) -> Row {
      let value = time.map { Phrase(Format.time($0)) } ?? words.noUsualTime
      return Row(id, name, end: .opens(value))
    }
    let kept = state.leaving
    return Page(
      .askLeaving, .list, wayOut: .back, title: words.leaveHome, lead: words.helpsCoffee,
      parts: [
        .rows([
          row("weekdays", words.weekdays, kept.weekday),
          row("weekends", words.weekends, kept.weekend),
        ])
      ],
      main: PageButton("save", words.shared.save, .main),
      others: [
        PageButton("differs", words.differs, .outline),
        PageButton("not-now", words.shared.notNow),
      ])
  }

  private static func wheel(
    _ id: PageID, _ state: State, _ now: Snapshot, _ words: QuestionWords
  ) -> Page {
    let weekend = id == .leavingWeekends
    let name = weekend ? words.weekends : words.weekdays
    let held = weekend ? state.leaving.weekend : state.leaving.weekday
    // The wheel starts at the plan's wake-up.
    let time = state.wheel ?? held ?? now.plan?.line(.unlock)?.time
    guard let time else { return quiet(id, words) }
    return Page(
      id, .list, wayOut: .back, title: name,
      parts: [.timePicker(id: "time", name: name, value: time)],
      main: PageButton("done", words.shared.done, .main),
      others: [PageButton("none", words.noUsualTime, .outline)])
  }

  private static func offer(_ now: Snapshot, _ words: QuestionWords) -> Page {
    guard let said = said(now) else { return quiet(.offer, words) }
    // "Keep" is the no. A late event is about tonight only, so it also offers no lock at all.
    let third = isLateEvent(now) ? [PageButton("skip", words.shared.skipTonight)] : []
    return Page(
      .offer, .above, wayOut: .close, title: said.title, lead: said.detail,
      main: PageButton("accept", said.accept, .main),
      others: [PageButton("keep", said.keep, .outline)] + third)
  }
}
