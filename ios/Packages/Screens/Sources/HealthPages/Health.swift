import Foundation
import Promises
import Words

/// The questions about someone's health, what follows from them, and notes to take to a doctor. Each
/// answer goes to the plan, which decides what may be offered. No page here names a condition nobody
/// ticked.
public enum Health: Feature {
  public static let pages: [PageID] = [
    .healthCheck, .testsOff, .healthSigns, .signsWhenSleepy, .seeADoctor, .doctorNotes,
  ]

  public struct State: Sendable, Equatable {
    /// Ticked on a page and not sent. They're gone when it closes.
    var conditions: Set<Condition> = []
    var signs: Set<HealthSign> = []
    /// The lines of the notes that someone turned on. Nothing goes in by itself.
    var included: Set<NoteLine> = []
    var inMyWords = ""
  }

  /// The rows of the health check. Which one was ticked never leaves the page.
  enum Condition: String, Sendable, CaseIterable { case pregnant, epilepsy, bipolar, medicine }

  static let words = HealthWords(name: .current)
  static var shared: SharedWords { words.shared }

  /// Whether to ask what happens at night: once, after two weeks, and only of someone who said they
  /// have trouble sleeping. A hard time or an illness is not the moment.
  public static func shouldAskSigns(_ now: Snapshot) -> Bool {
    hears(now) && now.situation.contains(.troubleSleeping) && !now.lock.isNight
      && now.situation.isDisjoint(with: [.hardTime, .ill])
      && now.own[.health]?.askedSigns != true
      && now.nights.filter(\.locked).count >= Numbers.nightsBeforeSigns
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight { return whileLocked(id, now) }
    if !hears(now), tellsThePlan.contains(id) { return planAway(id, now) }
    return switch id {
    case .testsOff: testsOff
    case .healthSigns, .signsWhenSleepy: signs(id, state)
    case .seeADoctor: seeADoctor(state)
    case .doctorNotes: notes(state, now)
    default: check(state)
    }
  }

  private static func lockedUntil(_ now: Snapshot) -> Date? {
    if case .locked(let span) = now.lock.outlook { span?.unlock } else { nil }
  }

  /// A page left open while the lock comes asks nothing more.
  private static func whileLocked(_ id: PageID, _ now: Snapshot) -> Page {
    let until = lockedUntil(now)
    let title = until.map { shared.appsLockedUntil(now.clock($0)) } ?? shared.tonight
    return Page(
      id, .above, wayOut: .close, title: title, lead: until == nil ? nil : shared.callsStillWork,
      main: PageButton("done", shared.ok, .main))
  }

  static let tellsThePlan: Set<PageID> = [.healthCheck, .healthSigns, .signsWhenSleepy]

  /// Whether the plan is here to hear an answer, or there's none yet.
  static func hears(_ now: Snapshot) -> Bool {
    now.planState != .reading && now.planState != .unreadable
  }

  /// Nothing is asked of someone whose earlier answers can't be seen: they could be lost, or be
  /// answered over.
  static func planAway(_ id: PageID, _ now: Snapshot) -> Page {
    guard now.planState == .unreadable else {
      return Page(id, .list, wayOut: .close, title: shared.yourPlan)
    }
    var parts: [Part] = []
    if case .locks(let span?) = now.lock.outlook {
      parts.append(.words(shared.appsStillLock(at: now.clock(span.lock))))
    }
    return Page(
      id, .list, wayOut: .close, title: shared.yourPlan, lead: shared.planCantBeRead, parts: parts,
      main: PageButton("try-again", shared.tryAgain, .main))
  }

  static let tryAgain = (try? OwnCommand("app", "tryAgain")).map { [PageStep.send(.own($0))] } ?? []

  // MARK: - The health check

  private static func check(_ state: State) -> Page {
    let ticked = Set(state.conditions.map(\.rawValue))
    return Page(
      .healthCheck, .list, wayOut: .close, title: words.doAnyApply, lead: words.canBeRisky,
      parts: [
        .choices(
          id: "conditions", Condition.allCases.map { Choice($0.rawValue, words.condition($0)) },
          chosen: ticked, many: true)
      ],
      main: ticked.isEmpty
        ? PageButton("none", shared.noneOfThese, .main)
        : PageButton("some", shared.continueOn, .main),
      others: [PageButton("skip", words.skipTests)])
  }

  private static var testsOff: Page {
    Page(
      .testsOff, .above, wayOut: .back, title: words.testsAreOff, lead: words.askADoctorFirst,
      main: PageButton("done", shared.ok, .main),
      others: [PageButton("change", words.changeAnswers)])
  }

  // MARK: - What happens at night

  private static func signs(_ id: PageID, _ state: State) -> Page {
    Page(
      id, .list, wayOut: .close, title: words.doAnyHappen, lead: words.asksOnce,
      parts: [
        .choices(
          id: "signs", HealthSign.allCases.map { Choice($0.rawValue, words.sign($0)) },
          chosen: Set(state.signs.map(\.rawValue)), many: true)
      ],
      main: PageButton(
        "signs-set", shared.continueOn, .main, enabled: !state.signs.isEmpty),
      others: [PageButton("no-signs", shared.noneOfThese)])
  }

  private static func seeADoctor(_ state: State) -> Page {
    let said = HealthSign.allCases.filter(state.signs.contains).compactMap(words.said)
    let warning: [Part] = state.signs.contains(.sleepyByDay) ? [.warning(words.dontDrive)] : []
    return Page(
      .seeADoctor, .above, wayOut: .close, title: words.talkToADoctor, lead: said.first,
      parts: warning + said.dropFirst().map(Part.words),
      main: PageButton("notes", words.makeNotes, .main),
      others: [PageButton("done", words.alreadySeen, .outline)])
  }
}

extension Snapshot {
  func clock(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }
}
