import Foundation
import PlanEngine
import Promises
import Words

/// Sunday, one page at a time: what held, the question about lying awake, then one change or why
/// there's none.
enum ReviewPages {
  static func first(_ looking: Looking, _ words: SundayWords) -> Page {
    looking.freeWeek.map { freeTime($0, looking, words) } ?? held(.sunday, looking, words)
  }

  /// What held, which comes first unless there's free time to tell.
  static func held(_ id: PageID, _ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    guard looking.ready, let week = looking.week, let lock = looking.usualLock else {
      return Page(
        id, .list, wayOut: .close, title: words.firstWeek, lead: words.nothingToCheck)
    }
    if looking.first { return firstSunday(week, lock, words) }
    var sentences: [Phrase] = []
    let woke = week.wakeWentWell ? week.usualWake : nil
    if week.lockWentWell { sentences.append(words.lockedOn(week.locked, of: week.known)) }
    if !looking.planChanged, now.plan != nil { sentences.append(words.changedNothing) }
    var parts: [Part] = looking.wakeChart(week, words).map { [.chart($0)] } ?? []
    parts += sentences.map { .words($0) }
    return Page(
      id, .list, wayOut: id == .sunday ? .close : .back, step: step(id, looking),
      title: woke.map {
        words.gotUp(Format.time($0), week.near, of: week.wakes.count)
      } ?? words.yourWeek,
      parts: parts, main: PageButton("next", words.shared.next, .main))
  }

  /// It compares with nothing, and works without a watch.
  private static func firstSunday(_ week: Week, _ lock: TimeOfDay, _ words: SundayWords) -> Page {
    let right = words.isRight(Format.time(lock))
    let counted = week.lockWentWell ? words.lockedOn(week.locked, of: week.known) : nil
    return Page(
      .sunday, .list, wayOut: .close, title: counted ?? right,
      lead: counted == nil ? nil : right,
      parts: [
        .choices(
          id: "lock",
          [
            Choice("early", words.tooEarly, detail: words.chooseLater),
            Choice("right", words.aboutRight),
            Choice("late", words.tooLate, detail: words.chooseEarlier),
          ], chosen: [], many: false)
      ])
  }

  static func awake(_ looking: Looking, _ words: SundayWords) -> Page {
    guard looking.asksAwake else { return nothing(.sundayAwake, words) }
    return Page(
      .sundayAwake, .list, wayOut: .back, step: step(.sundayAwake, looking),
      title: words.oneQuestion, lead: words.awake,
      parts: [
        .choices(
          id: "awake", [Choice("yes", words.shared.yes), Choice("no", words.shared.no)],
          chosen: [], many: false)
      ])
  }

  static func next(_ looking: Looking, _ words: SundayWords) -> Page {
    let now = looking.now
    let step = step(.sundayNext, looking)
    if looking.offersJustTheLock { return justTheLock(words) }
    if let offer = looking.change, case .earlier(let lock) = offer.change,
      let old = looking.usualLock
    {
      let wanted = now.facts.value(.wantsMoreSleep, at: now.now) == true
      return Page(
        .sundayNext, .list, wayOut: .back, step: step,
        title: words.lockEarlier(lock.minutes(to: old)),
        lead: wanted ? words.wantedMore : words.wentWell,
        parts: [
          .choices(
            id: "change",
            [
              Choice(
                "yes", words.yesAt(Format.time(lock)),
                detail: looking.holdsTonight(lock) ? words.fromTonight : words.fromTomorrow),
              Choice("keep", words.keepPlan, detail: words.wontAsk),
              Choice("broken", words.somethingIsntWorking),
            ], chosen: [], many: false)
        ])
    }
    // Every other change has its own page.
    if looking.change != nil {
      return Page(
        .sundayNext, .list, wayOut: .back, step: step, title: words.tryNext,
        main: PageButton("offer", words.shared.next, .main),
        others: [PageButton("broken", words.somethingIsntWorking, .outline)])
    }
    let held = now.facts.value(.earlierStopped, at: now.now) == false
    return Page(
      .sundayNext, .list, wayOut: .back, step: step,
      title: words.staysAsItIs, lead: held ? words.heldThisWeek : words.why(now.holdingStill),
      main: PageButton("done", words.shared.done, .main),
      others: [PageButton("broken", words.somethingIsntWorking, .outline)])
  }

  private static func justTheLock(_ words: SundayWords) -> Page {
    Page(
      .sundayNext, .list, wayOut: .close, title: words.justTheLock, lead: words.justTheLockLead,
      parts: [.bullets(words.justTheLockPoints)],
      main: PageButton("use", words.useJustTheLock, .main),
      others: [PageButton("plan", words.keepWholePlan, .outline)])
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
    guard let lock = looking.nextLock, let night = looking.night else {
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
      .sundayDone, .above,
      title: looking.kept.keptPlan == night
        ? words.staysTheSame : said(lock, looking, words),
      lead: words.nextReview(Format.monthDay(next, in: now.calendar)),
      main: PageButton("close", words.shared.close, .main),
      others: monthJustEnded(looking, words))
  }

  /// On the first Sunday of a month, the one that ended.
  private static func monthJustEnded(_ looking: Looking, _ words: SundayWords) -> [PageButton] {
    guard let night = looking.night, night.day <= 7, looking.month != nil,
      let name = looking.monthName
    else { return [] }
    return [PageButton("month", words.summary(name))]
  }

  static func nothing(_ id: PageID, _ words: SundayWords) -> Page {
    Page(id, .list, wayOut: .close, title: words.nothingToAsk)
  }

  /// The pages this Sunday has, so each can say which it is.
  static func step(_ id: PageID, _ looking: Looking) -> Phrase? {
    let pages: [PageID] =
      [.sunday] + (looking.freeWeek == nil ? [] : [.sundayHeld])
      + (looking.asksAwake ? [.sundayAwake] : []) + [.sundayNext]
    // Once it's answered the question is gone, and the last page is counted without it.
    guard let index = pages.firstIndex(of: id) else { return nil }
    return Phrase("\(index + 1) of \(pages.count)")
  }
}
