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
    answeredHere = []
    async let gallery = phone.ask(.widgetGallery)
    async let screenTime = phone.already(.screenTime)
    async let notifications = phone.already(.notifications)
    async let hasMore = sleep?.hasMoreToAsk()
    var answers = allowed
    answers[.widgetGallery] = await gallery
    if let answer = await screenTime { answers[.screenTime] = answer }
    if let answer = await notifications { answers[.notifications] = answer }
    let more = await hasMore
    if let more { answers[.health] = more ? nil : true }
    // Someone may have answered one of them meanwhile, and that's newer.
    for question in answeredHere { answers[question] = allowed[question] }
    let isMore = answeredHere.contains(.health) ? healthHasMore : more ?? healthHasMore
    let isNews = answers != allowed || isMore != healthHasMore
    if isNews { (allowed, healthHasMore) = (answers, isMore) }
    keepWhatItSaid()
    if isNews { hasChanged() }
  }

  /// They've just answered it.
  func answered(_ question: SystemQuestion, _ answer: Bool) {
    answeredHere.insert(question)
    allowed[question] = answer
    if phoneSaid != nil { keepWhatItSaid() }
  }

  private func keepWhatItSaid() {
    let said = PhoneSaid(allowed, healthHasMore: healthHasMore)
    guard said != phoneSaid else { return }
    phoneSaid = said
    starter.keep(said)
  }

  /// What the first page needs and would otherwise be read in its own time: the parts ask iPhone, and the
  /// plan is read once through, away from the thread that draws.
  func readAhead() async {
    guard !starter.firstPage.isUp, let plan = started.plan else { return }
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
