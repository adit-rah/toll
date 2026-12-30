import Foundation
import Pages
import Promises

/// What a page, or a button outside the app, asks for, carried out in order.
extension AppHost {
  /// The commands of one tap, in their order, and then one look at how things stand. What comes back
  /// goes to the page.
  public func carryOut(together steps: [PageStep]) async -> [PageInput] {
    lastLook = nil
    let tap = starter.tap(started.lock)
    defer { tap.over() }
    // Whoever wants out never waits for another tap.
    if !steps.contains(where: \.goesFirst) {
      let before = lastTap
      lastTap = tap
      await before?.passed()
    }
    tap.begin()
    return await Tap.$current.withValue(tap) { await carryOut(steps, of: tap) }
  }

  private func carryOut(_ steps: [PageStep], of tap: Tap) async -> [PageInput] {
    var failed: [PageInput] = []
    var planShouldHear = false
    let isGone = answersWhatsGone(steps)
    for (index, step) in steps.enumerated() {
      guard case .send(let command) = step else { continue }
      // Not its yes, nor the skip offered beside it. A no still counts as "not now", and what
      // they chose for themselves is still done.
      if isGone, command.goesWithItsOffer { continue }
      tap.rest = steps[(index + 1)...].compactMap(\.lockCommand)
      // Only a page's tap comes this way.
      let wasOpen = command.mayLockByHand && isLocked == false
      if command.asksTheShop { tap.pass() }
      let taken = await send(command)
      if wasOpen, isLocked == true {
        for case let part as any LockFelt in keepers { part.lockedByTap() }
      }
      if !taken { failed.append(.failed(.send(command))) }
      // Whoever wants out never waits for the plan.
      if case .lock = command {} else { planShouldHear = true }
    }
    if planShouldHear { await tellPlan() }
    replan()
    return failed
  }

  /// Whether the tap answers an offer that isn't offered any more. The page has closed, so
  /// whichever is open says that it didn't go through: only of a yes or tonight's skip, when nothing
  /// else they chose was done, and never of the offer they've just answered.
  private func answersWhatsGone(_ steps: [PageStep]) -> Bool {
    let commands = steps.compactMap { if case .send(let command) = $0 { command } else { nil } }
    let answers = commands.compactMap { command -> (PlanOffer.ID, Bool)? in
      if case .plan(.answer(let id, let yes)) = command { (id, yes) } else { nil }
    }
    guard let (id, yes) = answers.first else { return false }
    let now = clock()
    guard started.plan?.offer(at: now)?.id != id else {
      answeredOffer = id
      if refusal?.isLate == true { refusal = nil }
      return false
    }
    let isAsked = yes || commands.contains(.lock(.skipTonight))
    let isAllOfIt = commands.allSatisfy(\.isOfTheAnswer)
    if isAsked, isAllOfIt, id != answeredOffer, let state = started.lock?.status(at: now).state {
      refusal = RefusalSaid(why: .notDone, state: state, asked: now, at: now, isLate: true)
    }
    return true
  }

  /// Carries out what a page asked for. What comes back goes to the page.
  public func carryOut(_ step: PageStep) async -> PageInput? {
    switch step {
    // A command nobody takes is a failure the page is told of, never silence.
    case .send: return await carryOut(together: [step]).first
    // iPhone never says whether they said yes: the answer only means asked, and the nights read.
    case .ask(.health) where sleep != nil:
      await sleep?.ask()
      await readSleep()
      healthHasMore = false
      answered(.health, true)
      replan()
      return .answered(.health, true)
    case .chooseApps(let id):
      guard let apps = await phone.chooseApps(for: id) else { return nil }
      let isKept = await hand(apps, for: id)
      replan()
      return isKept ? .choseApps(id, apps.count) : .failed(step)
    case .ask(let question):
      if question == .chooseApps || question == .chooseAlwaysOpen,
        let apps = await phone.chooseApps(question)
      {
        let isKept = await hand(apps)
        allowed[question] = isKept
        replan()
        return .answered(question, isKept)
      }
      if let answer = await answer(question) {
        answered(question, answer)
        // The lock still has what it read before they were asked.
        if question == .screenTime, answer {
          await started.lock?.look(at: clock())
          asked = nil
        }
        await tellPlan()
        replan()
        return .answered(question, answer)
      }
    case .call(let number): return await phone.call(number) ? nil : .failed(step)
    case .text(let number): return await phone.text(number) ? nil : .failed(step)
    case .openLink(let link): return await phone.open(link) ? nil : .failed(step)
    case .share(let shared): return await phone.shareMade(shared) ? nil : .failed(step)
    // Listening answers only when it can't, and stopping with what was heard.
    case .listen: return ears?.listen() == true ? nil : .heard("")
    case .stopListening: return .heard(await ears?.heard() ?? "")
    // The stage turns its own pages.
    case .go(let page): went(to: page)
    case .back, .close, .fade: break
    }
    return nil
  }

  /// A command from outside the pages, such as a button on the Home Screen, on a host made for it with
  /// the app's own parts. It never refreshes, so whoever shows pages goes on hearing them. What comes
  /// back is what the lock said, when it was the lock.
  @discardableResult
  public func carryOut(fromOutside command: AppCommand) async -> LockAnswer? {
    let isWayOut = if case .lock(let asked) = command { asked.isWayOut } else { false }
    if !isWayOut { take(await starter.start(at: clock(), in: calendar())) }
    // Offered to the parts that watch, so that nothing they keep outlasts the change.
    for case let part as any WatchingPart in keepers {
      _ = await part.carryOut(command, at: clock())
    }
    if case .lock(let asked) = command {
      while !isWayOut, started.lock == nil,
        let more = await starter.rest(at: clock(), in: calendar())
      {
        take(more)
      }
      let now = clock()
      let answer: LockAnswer? =
        if isWayOut {
          await wayOut(asked, at: now) { [self] in
            take(await starter.start(at: now, in: calendar()))
            return started.lock
          }
        } else {
          await started.lock?.send(asked, at: now)
        }
      self.asked = nil
      await started.messages?.messages.heard(command, at: now)
      // Nothing more is waited for: whoever tapped is waiting. A plan that isn't read yet is planned
      // for by the wake that every launch makes.
      guard !isLockSilent else { return nil }
      await lockCatchesUp()
      _ = snapshotForAll()
      await replan(appIsOpen: false)?.value
      await starter.settled()
      return answer
    }
    if await answeredOutside(command) { return nil }
    // A part that's still being read would lose what was tapped.
    while let more = await starter.rest(at: clock(), in: calendar()) { take(more) }
    // Parts learn what's true now from being asked what they show.
    _ = ownLook()
    _ = await send(command)
    if case .lock = command {} else { await tellPlan() }
    await lockCatchesUp()
    _ = snapshotForAll()
    await replan(appIsOpen: false)?.value
    await starter.settled()
    return nil
  }

  private var ears: (any HearingPart)? {
    keepers.lazy.compactMap { $0 as? any HearingPart }.first
  }
}

extension AppCommand {
  /// Apple's sheet may be up for as long as someone looks at it. One sheet at a time is the shop's to see to.
  fileprivate var asksTheShop: Bool {
    switch self {
    case .window(.buy), .window(.restore), .window(.choseFree): true
    default: false
    }
  }
  fileprivate var mayLockByHand: Bool {
    switch self {
    case .lock(.lockNow), .lock(.turnIn), .lock(.resume): true
    default: false
    }
  }
}

extension AppCommand {
  /// Nothing they chose for themselves. A review is noted as seen whatever they answered.
  fileprivate var isOfTheAnswer: Bool {
    if case .plan(.told(PlanQuestion.reviewed.rawValue, _)) = self { return true }
    if case .plan(.answer) = self { return true }
    return self == .lock(.skipTonight)
  }
  fileprivate var goesWithItsOffer: Bool {
    switch self {
    case .plan(.answer(_, yes: true)), .lock(.skipTonight): true
    default: false
    }
  }
}

extension PageStep {
  fileprivate var lockCommand: LockCommand? {
    if case .send(.lock(let command)) = self { command } else { nil }
  }
  fileprivate var goesFirst: Bool { lockCommand?.goesFirst == true }
}
