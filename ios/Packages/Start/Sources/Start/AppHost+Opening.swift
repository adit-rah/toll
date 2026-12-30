import Foundation
import Promises

/// What an opening asks iPhone. The first page waits for none of it.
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
