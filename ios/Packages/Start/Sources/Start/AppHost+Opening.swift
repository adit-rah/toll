import Foundation
import Promises
import SleepRecord

/// What an opening asks iPhone, and what the parts are told as they're read in. The first page waits for
/// none of the asking.
extension AppHost {
  /// What iPhone said the last time, for the first page of this run. False when that isn't known.
  func goByWhatItSaid() async -> Bool {
    guard phoneSaid == nil else { return true }
    guard let said = await starter.phoneSaid(), phoneSaid == nil else { return phoneSaid != nil }
    phoneSaid = said
    // What they've answered since the app was opened is newer.
    allowed = said.answers.merging(allowed) { $1 }
    healthHasMore = said.healthHasMore
    return true
  }

  /// Put on the Home Screen or taken off it, answered before this launch, or changed in Settings while
  /// the app was away. None has to wait for another.
  func askThePhone() async {
    askings += 1
    let asking = askings
    async let gallery = phone.ask(.widgetGallery)
    async let screenTime = phone.already(.screenTime)
    async let notifications = phone.already(.notifications)
    async let hasMore = sleep?.hasMoreToAsk()
    let (widget, more) = (await gallery, await hasMore)
    let said = [
      (SystemQuestion.screenTime, await screenTime), (.notifications, await notifications),
    ]
    var (answers, isMore) = (allowed, healthHasMore)
    // Without a widget there's no answer, and that is one.
    if isNews(.widgetGallery, at: asking) { answers[.widgetGallery] = widget }
    for (question, answer) in said where isNews(question, answer != nil, at: asking) {
      answers[question] = answer
    }
    if isNews(.health, more != nil, at: asking) {
      (answers[.health], isMore) = (more == false ? true : nil, more ?? false)
    }
    let hasNews = answers != allowed || isMore != healthHasMore
    if hasNews { (allowed, healthHasMore) = (answers, isMore) }
    keepWhatItSaid()
    if hasNews { hasChanged() }
  }

  /// Whether what iPhone says goes over what's known. An asking that began later, or an answer they gave
  /// after this one began, is newer. When it says nothing, only what the last opening knew is over.
  private func isNews(_ question: SystemQuestion, _ isSaid: Bool = true, at asking: Int) -> Bool {
    guard isSaid else { return heard[question] == nil }
    if let last = heard[question], last >= asking { return false }
    heard[question] = asking
    return true
  }

  /// They've just answered it.
  func answered(_ question: SystemQuestion, _ answer: Bool) {
    heard[question] = askings
    allowed[question] = answer
    if phoneSaid != nil { keepWhatItSaid() }
  }

  private func keepWhatItSaid() {
    let said = PhoneSaid(allowed, healthHasMore: healthHasMore)
    guard said != phoneSaid else { return }
    phoneSaid = said
    starter.keep(said)
  }

  /// None waits for another: each asks iPhone something else.
  func partsReadAhead() async {
    let (now, calendar) = (clock(), calendar())
    let all = keepers.map { part in Task { await part.readAhead(at: now, in: calendar) } }
    for one in all { await one.value }
  }

  /// What the first page needs and would otherwise be read in its own time: the parts ask iPhone, and the
  /// plan and the parts' files are read once through, away from the thread that draws.
  func readAhead() async {
    guard !starter.firstPage.isUp else { return }
    let phone = starter.phone
    let files = Task.detached(executorPreference: starter.threads.files, priority: .userInitiated) {
      phone.readFilesAhead()
    }
    await readPlanAhead()
    _ = await soon(files)
  }

  private func readPlanAhead() async {
    guard let plan = started.plan else { return }
    let (now, calendar) = (clock(), calendar())
    let reading = Task.detached(executorPreference: starter.threads.plan, priority: .userInitiated)
    {
      _ = plan.tonight(Night(containing: now, in: calendar))
      _ = plan.offer(at: now)
      _ = plan.facts(at: now)
    }
    _ = await soon(reading)
  }

  /// The page that's on its way comes before what nobody is looking at.
  func letThePageGoFirst() async {
    changed()
    guard quiet != .zero else { return }
    await starter.firstPage.shown(within: partPatience)
  }

  /// Only a plan that can be read is told: one that can't would forget it. The look it's told from is
  /// the page's too, unless that made the plan another.
  func tellPlan() async {
    guard isKnown, let plan = started.plan, plan.canRead() else { return }
    let now = recentLook()
    lastLook = now
    for part in keepers {
      if let times = part.calendarTimes(now) {
        let day = now.calendar.startOfDay(for: now.now)
        let isKnown = toldTimes.map {
          $0.day == day && $0.last == times.lastEnd && $0.first == times.firstStart
        }
        if isKnown != true {
          toldTimes = (day, times.lastEnd, times.firstStart)
          lastLook = nil
          plan.calendarTimes(lastEnd: times.lastEnd, firstStart: times.firstStart, at: now.now)
        }
      }
      for command in part.tellsPlan(now) where !isKnown(week: command, on: now) {
        _ = await plan.send(command, at: now.now)
        lastLook = nil
      }
    }
  }
  /// The calendar's week comes at every look, and is only news when it's another.
  private func isKnown(week command: PlanCommand, on now: Snapshot) -> Bool {
    guard case .calendarWeek = command else { return false }
    let today = now.calendar.startOfDay(for: now.now)
    if let toldWeek, toldWeek == (command, today) { return true }
    toldWeek = (command, today)
    return false
  }

  /// Takes in what friends sent and sends what's waiting. Nothing waits for it: it asks a server.
  func lookForFriends() {
    guard let friends = started.friends?.friends else { return }
    Task {
      let before = friends.now(at: clock())
      await friends.lookAgain(at: clock())
      if friends.now(at: clock()) != before { hasChanged() }
    }
  }

  func handOver() {
    for case let part as any GivingPart in keepers {
      // Not waited for: a part may first have to ask a store that never answers.
      Task {
        await part.give { [weak self] command in
          guard case .friends(let asked) = command, let self,
            let friends = self.started.friends?.friends
          else { return false }
          return await friends.send(asked, at: self.clock())
        }
      }
    }
  }

  /// Hands the plan every night Health has now. Nothing when they can't be read.
  public func readSleep() async {
    if let at = await sleep?.outside(at: clock()), at != outsideAt {
      outsideAt = at
      hasChanged()
    }
    guard let sleep, let plan = started.plan, let nights = await sleep.nights(at: clock()) else {
      return
    }
    plan.read(nights: nights, at: clock())
    hasChanged()
    replan()
  }
}

extension Starter {
  /// Nil when nothing was kept, or it can't be read now.
  nonisolated func phoneSaid() async -> PhoneSaid? {
    let phone = phone
    return await soon(
      Task.detached(executorPreference: threads.said, priority: .userInitiated) {
        () -> PhoneSaid? in
        switch phone.said?.read() {
        case .value(let said), .part(let said, _): said
        default: nil
        }
      }) ?? nil
  }
  /// Nobody waits for the disk. The file is the one of the parts that are in now: once everything is being
  /// deleted, it writes nothing.
  nonisolated func keep(_ said: PhoneSaid) {
    guard let file = phone.said else { return }
    Task.detached(executorPreference: threads.said) { _ = file.write(said) }
  }

  /// Comes back once someone has a page in front of them, or after `limit`.
  public nonisolated func pageIsUp(within limit: Duration) async {
    await firstPage.shown(within: limit)
  }
}
