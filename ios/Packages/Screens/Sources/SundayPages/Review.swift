import Foundation
import Pages
import PlanEngine
import Promises
import Words

/// Sunday, one page at a time: what held, the question about lying awake, then one change or why
/// there's none.
enum ReviewPages {
  static func first(_ looking: Looking, _ words: SundayWords) -> Page {
    if looking.quiet { return lockOnly(.sunday, looking, words) }
    if let free = freeWeek(looking) { return freeTime(free, looking, words) }
    return week(.sunday, looking, words)
  }

  /// The page on free time, when there's one. The first Sunday has only its one question.
  static func freeWeek(_ looking: Looking) -> FreeWeek? {
    looking.ready && !looking.first && looking.usualLock != nil ? looking.freeWeek : nil
  }

  private static func freeTime(_ free: FreeWeek, _ looking: Looking, _ words: SundayWords) -> Page {
    var parts: [Part] = [.chart(looking.freeChart(free, words))]
    if let more = free.more {
      let now = looking.now
      let days = free.mostly.map {
        Format.weekday(now.date(of: free.evenings[$0].night), in: now.calendar)
      }
      let said =
        more > 0
        ? words.moreThanLastWeek(more, mostly: days)
        : more < 0 ? words.lessThanLastWeek(-more) : words.sameAsLastWeek
      parts.append(.words(said))
    }
    if let spent = free.wellSpent {
      let said = words.shared.wellSpent(spent.well, of: spent.of)
      parts.append(.rows([Row("well", words.shared.freeTime, end: .nothing(said))]))
    }
    return Page(
      .sunday, .view, wayOut: .close, step: step(.sunday, looking),
      title: words.hadFree(free.total), parts: parts,
      main: PageButton("next", words.shared.next, .main), flow: .review)
  }

  /// The quiet review: how often apps locked, if that went well, and nothing to answer.
  private static func lockOnly(_ id: PageID, _ looking: Looking, _ words: SundayWords) -> Page {
    let counted = looking.week.flatMap {
      looking.ready && $0.lockWentWell ? words.lockedOn($0.locked, of: $0.known) : nil
    }
    return Page(
      id, .view, wayOut: .close, title: counted ?? words.yourWeek,
      main: PageButton("close", words.shared.close, .main), flow: .review)
  }

  static func week(_ id: PageID, _ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    guard looking.ready, let week = looking.week, let lock = looking.usualLock else {
      return Page(
        id, .view, wayOut: .close, title: words.firstWeek, lead: words.nothingToCheck, flow: .review
      )
    }
    if looking.first { return firstSunday(week, lock, words) }
    var sentences: [Phrase] = []
    let woke = week.wakeWentWell ? week.usualWake : nil
    if week.lockWentWell { sentences.append(words.lockedOn(week.locked, of: week.known)) }
    if !looking.planChanged, now.plan != nil { sentences.append(words.changedNothing) }
    var parts: [Part] = looking.wakeChart(week, words).map { [.chart($0)] } ?? []
    if !sentences.isEmpty { parts.append(.words(together(sentences))) }
    return Page(
      id, .view, wayOut: id == .sunday ? .close : .back, step: step(id, looking),
      title: woke.map {
        words.gotUp(Format.time($0), week.near, of: week.wakes.count)
      } ?? words.yourWeek,
      parts: parts, main: PageButton("next", words.shared.next, .main), flow: .review)
  }

  private static func together(_ sentences: [Phrase]) -> Phrase {
    Phrase(
      sentences.map(\.text).joined(separator: " "),
      spoken: sentences.map(\.voice).joined(separator: " "))
  }

  /// It compares with nothing, and works without a watch.
  private static func firstSunday(_ week: Week, _ lock: TimeOfDay, _ words: SundayWords) -> Page {
    let right = words.isRight(Format.time(lock))
    let counted = week.lockWentWell ? words.lockedOn(week.locked, of: week.known) : nil
    return Page(
      .sunday, .view, wayOut: .close, title: counted ?? right,
      lead: counted == nil ? nil : right,
      parts: [
        .choices(
          id: "lock",
          [
            Choice("early", words.tooEarly, detail: words.chooseLater),
            Choice("right", words.aboutRight),
            Choice("late", words.tooLate, detail: words.chooseEarlier),
          ], chosen: [], many: false)
      ], flow: .review)
  }

  static func awake(_ looking: Looking, _ words: SundayWords) -> Page {
    guard looking.asksAwake else { return nothing(.sundayAwake, words) }
    return Page(
      .sundayAwake, .view, wayOut: .back, step: step(.sundayAwake, looking),
      title: words.oneQuestion, lead: words.awake,
      parts: [
        .choices(
          id: "awake", [Choice("yes", words.shared.yes), Choice("no", words.shared.no)],
          chosen: [], many: false)
      ], flow: .review)
  }

  static func unlocks(_ looking: Looking, _ words: SundayWords) -> Page {
    guard looking.asksUnlocks else { return nothing(.sundayUnlocks, words) }
    return Page(
      .sundayUnlocks, .view, wayOut: .back, step: step(.sundayUnlocks, looking),
      title: words.fitBetter, parts: [unlockAnswers(words)], flow: .review)
  }

  static func unlockAnswers(_ words: SundayWords) -> Part {
    .choices(
      id: "unlocks",
      [
        Choice("time", words.anotherTime), Choice("apps", words.otherApps),
        Choice("keep", words.keepPlan),
      ], chosen: [], many: false)
  }

  static func next(_ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    let step = step(.sundayNext, looking)
    if looking.offersJustTheLock { return justTheLock(words) }
    // With another time on some nights, a yes changes more than this page says: the offer's own
    // page says it all.
    if let offer = looking.change, case .earlier(let lock) = offer.change,
      let old = looking.usualLock, looking.everyNightAlike
    {
      let wanted = now.facts.value(.wantsMoreSleep, at: now.now) == true
      return Page(
        .sundayNext, .view, wayOut: .back, step: step,
        title: words.lockEarlier(lock.minutes(to: old)),
        lead: earlierLead(wanted ? words.wantedMore : words.wentWell, words),
        parts: [
          .choices(
            id: "change",
            [
              Choice(
                "yes", words.yesAt(Format.time(lock)),
                detail: looking.holdsTonight(lock) ? words.fromTonight : words.fromTomorrow),
              Choice("keep", words.keepPlan, detail: words.wontAsk),
              Choice("enough", words.enoughEarlier),
            ], chosen: [], many: false),
          .rows([broken(words)]),
        ], flow: .review)
    }
    // Every other change has its own page.
    if looking.change != nil {
      return Page(
        .sundayNext, .view, wayOut: .back, step: step, title: words.tryNext,
        parts: [.rows([broken(words)])], main: PageButton("offer", words.shared.next, .main),
        flow: .review)
    }
    let held = now.facts.value(.earlierStopped, at: now.now) == false
    return Page(
      .sundayNext, .view, wayOut: .back, step: step,
      title: words.staysAsItIs, lead: held ? words.heldThisWeek : words.why(now.holdingStill),
      parts: [.rows([broken(words)])], main: PageButton("done", words.shared.done, .main),
      flow: .review)
  }

  private static func broken(_ words: SundayWords) -> Row {
    Row("broken", words.somethingIsntWorking)
  }

  /// Every offer of an earlier night says it: an earlier lock isn't an earlier bedtime.
  private static func earlierLead(_ why: Phrase, _ words: SundayWords) -> Phrase {
    together([why, words.whenSleepy.phrase])
  }

  private static func justTheLock(_ words: SundayWords) -> Page {
    Page(
      .sundayNext, .view, wayOut: .close, title: words.justTheLock, lead: words.justTheLockLead,
      parts: [.bullets(words.justTheLockPoints)],
      main: PageButton("use", words.useJustTheLock, .main),
      others: [PageButton("plan", words.keepWholePlan, .quiet)], flow: .review)
  }

  private static func said(
    _ lock: (time: TimeOfDay, from: Looking.From), _ looking: Looking, _ words: SundayWords
  ) -> Phrase {
    let at = Format.time(lock.time)
    switch lock.from {
    case .tonight: return words.locksAt(at, tonight: true)
    case .tomorrow: return words.locksAt(at, tonight: false)
    case .day(let night):
      let now = looking.now
      return words.locksAt(at, on: Format.monthDay(now.date(of: night), in: now.calendar))
    }
  }

  /// What was chosen, said back from the times as they are now.
  static func done(_ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    guard let night = looking.night else {
      return nothing(.sundayDone, words)
    }
    // Once a month is the first Sunday of the next one.
    var following = night.adding(7, in: now.calendar)
    while now.facts.value(.reviewsMonthly, at: now.now) == true, following.day > 7 {
      following = following.adding(7, in: now.calendar)
    }
    let next = now.date(of: following)
    // Under their window, which is what a page like this shows.
    return Page(
      .sundayDone, .view,
      title: looking.kept.keptPlan == night
        ? words.staysTheSame : looking.nextLock.map { said($0, looking, words) } ?? words.saved,
      lead: words.nextReview(Format.monthDay(next, in: now.calendar)),
      parts: monthJustEnded(looking, words),
      main: PageButton("close", words.shared.close, .main), flow: .review)
  }

  /// On the first Sunday of a month, the one that ended.
  private static func monthJustEnded(_ looking: Looking, _ words: SundayWords) -> [Part] {
    guard let night = looking.night, night.day <= 7, looking.month != nil,
      let name = looking.monthName
    else { return [] }
    return [.rows([Row("month", words.summary(name))])]
  }

  static func nothing(_ id: PageID, _ words: SundayWords) -> Page {
    Page(id, .view, wayOut: .close, title: words.nothingToAsk, flow: .review)
  }

  /// The pages this Sunday has, so each can say which it is.
  private static func step(_ id: PageID, _ looking: Looking) -> Phrase? {
    var pages: [PageID] = freeWeek(looking) == nil ? [.sunday] : [.sunday, .sundayWeek]
    if looking.asksAwake { pages.append(.sundayAwake) }
    if looking.asksUnlocks { pages.append(.sundayUnlocks) }
    pages.append(.sundayNext)
    // Once it's answered the question is gone, and the last page is counted without it.
    guard let index = pages.firstIndex(of: id) else { return nil }
    return Phrase("\(index + 1) of \(pages.count)")
  }
}
