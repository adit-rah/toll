import Foundation
import Pages
import Promises

/// One reading of what the parts say, made into what a page is shown. It's given all it reads and keeps
/// nothing, so it can be tested with no host.
@MainActor
struct Look {
  let now: Date
  let calendar: Calendar
  let status: LockStatus
  let started: Started
  let sky: SkyPlace
  var past: [PastNight] = []
  var allowed: [SystemQuestion: Bool] = [:]
  var healthHasMore = false
  var outsideAt: Date?
  /// The lock's "no", while it's still to be said.
  var refusal: RefusalSaid?
  var trouble: (any TroublePart)?
  var keepers: [any HostedPart] = []
  /// What the lock has already said it would do, this minute.
  var answers = Asked()

  /// With no lock nothing can be promised, so it reads as broken.
  static func status(_ lock: (any LockPart)?, mayNotLock: Bool, at now: Date) -> LockStatus {
    lock?.status(at: now)
      ?? LockStatus(
        .broken(.filesUnusable), span: nil, apps: 0, unlocksLeft: nil, version: 0,
        hasNoTimerToLock: mayNotLock)
  }

  func snapshot() -> Snapshot {
    let lock = started.lock
    let plan = started.plan
    var snapshot = Snapshot(
      now: now, calendar: calendar, lock: status, usual: lock?.usual(),
      rules: lock?.rules() ?? .init(), daytime: lock?.daytime() ?? [], nights: lock?.nights() ?? [],
      past: past,
      tonight: plan?.tonight(Night(containing: now, in: calendar)),
      offer: plan?.offer(at: now), holdingStill: plan?.holdingStill(at: now),
      planHistory: plan?.history() ?? [], situation: plan?.situation(at: now) ?? .notKnown,
      facts: plan?.facts(at: now) ?? Facts(), sky: sky,
      friends: started.friends?.friends.friends(at: now) ?? [],
      myLook: started.friends?.friends.myLook(), allowed: allowed,
      planState: started.planState(at: now),
      deletion: started.deletion,
      // No part, or not yet: that's never "no friends".
      friendsNow: started.friends?.friends.now(at: now) ?? .init(place: .unread, mayWrite: false),
      would: { [answers, status] command in
        answers.answer(command) { lock?.would(command, at: now) ?? .refused(.readOnly, status) }
      })
    snapshot.hasHome = lock?.places().contains(where: \.isHome) ?? false
    for part in keepers {
      part.fill(&snapshot)
      if let plan { (part as? any PlanWordsPart)?.fill(&snapshot, wordedBy: plan) }
    }
    let outside = FactKey<Bool>("outside.today")
    if let outsideAt, snapshot.facts.value(outside, at: now) == nil,
      calendar.isDate(outsideAt, inSameDayAs: now)
    {
      snapshot.facts[outside] = Fact(true, source: .measured(nights: 1), asOf: outsideAt)
    }
    if healthHasMore {
      snapshot.facts[FactKey<Bool>("health.moreToAsk")] = Fact(true, source: .told, asOf: now)
    }
    snapshot.snag = trouble?.snag()
    snapshot.snagToTell = trouble?.toTell(at: now, in: calendar, isNight: status.isNight)
    // What's gone for good comes before what the trouble part may know of.
    if started.lostSomething && !status.isNight { snapshot.snagToTell = .lost }
    if let off = started.messages?.messages.switchedOff(), !off.isEmpty {
      snapshot.own[OwnKey<Set<String>>("settings.off")] = off
    }
    addRefusal(to: &snapshot)
    // Asked last, so that it sees everything else.
    // A part that already asks for something, such as a gift that was paid for, goes first.
    let asking = FactKey<Message>("home.question")
    if snapshot.facts[asking] == nil, let part = started.messages?.messages,
      let line = part.question(for: snapshot) ?? part.card(for: snapshot)
    {
      snapshot.facts[asking] = Fact(line.message, source: .told, asOf: now)
    }
    return snapshot
  }

  private func addRefusal(to snapshot: inout Snapshot) {
    let now = snapshot.now
    // On whichever page is open, and at night too: it's gone if they close the app now.
    if (started.lock as? DooredLock)?.ahead?.unsaved.isEmpty == false {
      snapshot.facts[.lockUnsaved] = Fact(true, source: .told, asOf: now)
    }
    if let refusal {
      snapshot.facts[.lockRefused] = Self.said(refusal.why, refusal.at)
      if refusal.isLate {
        snapshot.facts[.lockRefusedLate] = Self.said(refusal.why, refusal.at)
      }
      return
    }
    guard let ahead = (started.lock as? DooredLock)?.ahead,
      let undone = ahead.undone(at: now)
    else { return }
    // It waits until a page has had it, and then stays as long as any other.
    let at = undone.seen ?? now
    snapshot.facts[.lockRefused] = Self.said(undone.why, at)
    snapshot.facts[.lockRefusedLate] = Self.said(undone.why, at)
  }

  private static func said(_ why: LockAnswer.Refusal, _ at: Date) -> Fact<LockAnswer.Refusal> {
    Fact(why, source: .told, asOf: at, ends: at.addingTimeInterval(RefusalSaid.lasts))
  }
}
