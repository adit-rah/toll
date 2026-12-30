import Foundation
import Pages
import Promises
import SleepRecord

/// What the pages run on: the started parts, read into one snapshot, and each step a page asks for
/// taken to the part it belongs to. It decides nothing a part decides.
@MainActor
public final class AppHost {
  let starter: Starter
  let phone: any AskingPhone
  /// Nil for the sky of the time zone the phone is in.
  private let sky: SkyPlace?
  let keepers: [any HostedPart]
  let sleep: (any SleepReading)?
  private let trouble: (any TroublePart)?
  private let past: (Date, Calendar) -> [PastNight]
  /// Asks iPhone to wake the app some time later.
  let later: () -> Void
  let clock: @MainActor () -> Date
  let calendar: @MainActor () -> Calendar

  private(set) var started = Started() { didSet { lastLook = nil } }
  var allowed: [SystemQuestion: Bool] = [:] { didSet { lastLook = nil } }
  /// What's kept of that for the next opening.
  var phoneSaid: PhoneSaid?
  /// How often iPhone was asked for all of them in this run.
  var askings = 0
  /// Which of those last answered each, or was the last when they answered it here.
  var heard: [SystemQuestion: Int] = [:]
  /// Health was chosen before the app read all it does now.
  var healthHasMore = false { didSet { lastLook = nil } }
  /// When a watch's daylight last said they'd been outside.
  private var outsideAt: Date? { didSet { lastLook = nil } }
  private var asked: (status: LockStatus, minute: Int, answers: Asked)?
  var refusal: RefusalSaid?
  private var answeredOffer: PlanOffer.ID?
  /// A page a button asked for, until whoever shows pages has opened it.
  public var toOpen: PageID?
  /// The page a widget's tap asked for, kept until the pages are up.
  var linked: PageID?
  /// The menu on a locked app opened this one, and no page has yet.
  private var isFromLockedMenu = false
  /// Asked once by each read of the app. Two may run at a launch, and only one of them hears yes.
  private var menus: [Task<Bool, Never>] = []
  var doors = FriendDoorsMemory()
  /// Something changed that no tap caused.
  public var changed: () -> Void = {}

  /// Apps were opened with no lock to ask, and iPhone took no timer that locks them again.
  var mayNotLock = false
  /// Apps were opened because the lock didn't answer, and it still hasn't.
  var isLockSilent = false
  /// The commands of the last tap. The next tap's go after them.
  private var lastTap: Tap?

  /// How long the taps have to stop before what nobody is looking at is worked out: the widget's days and
  /// what iPhone is to show later. Leaving the app does both at once. Zero never waits.
  let quiet: Duration
  /// The question a page last showed, and the day it did.
  var onPage: (id: Message.ID, day: Date)?
  var waiting: (work: Task<Void, Never>, since: ContinuousClock.Instant)?
  var owesReplan = false
  /// What iPhone is to show is to be decided again once the lock has done what it was asked.
  var waitsForLock = false
  /// Pages may still be read then, but nobody sees them.
  var isAway = false

  public init(
    _ starter: Starter, phone: any AskingPhone, keepers: [any HostedPart], sky: SkyPlace? = nil,
    clock: @escaping @MainActor () -> Date,
    calendar: @escaping @MainActor () -> Calendar,
    past: @escaping (Date, Calendar) -> [PastNight] = { _, _ in [] },
    sleep: (any SleepReading)? = nil,
    trouble: (any TroublePart)? = nil,
    later: @escaping () -> Void = {}, quiet: Duration = .zero
  ) {
    self.quiet = quiet
    self.starter = starter
    self.phone = phone
    self.keepers = keepers
    self.sleep = sleep
    self.sky = sky
    self.past = past
    self.later = later
    self.trouble = trouble
    self.clock = clock
    self.calendar = calendar
    starter.hears.tellTime(clock)
  }

  /// What a page sends for "Try again".
  static let tryAgain = try? OwnCommand("app", "tryAgain")
  /// What the card about the app itself sends once it's been read.
  static let heard = try? OwnCommand("trouble", "heard")

  /// False until the lock and the plan have been read. Pages shown before that would take a plan
  /// that's slow to read for none.
  public private(set) var isKnown = false
  /// They've been waited for long enough to say so. Something else may hold their files.
  public private(set) var isStuck = false

  /// At launch and at every return to the front.
  public func refresh() async {
    // Taken here and not at init, so that the host that's on screen is the one that hears.
    for keeper in keepers {
      keeper.changed = { [weak self] in
        self?.hasChanged()
        self?.replan()
      }
      keeper.planShouldHear = { [weak self] in
        Task {
          await self?.tellPlan()
          self?.hasChanged()
          self?.replan()
        }
      }
    }
    isAway = false
    hearTheLock()
    starter.whenUnsaved { [weak self] in Task { @MainActor in self?.hasChanged() } }
    // All at once, and only what can't be shown without is waited for.
    let isFirst = !starter.firstPage.isUp
    let answers = Task { await askThePhone() }
    let parts = Task { await partsReadAhead() }
    menus.append(Task { await starter.isFromLockedMenu(at: clock()) })
    async let isSaid = goByWhatItSaid()
    take(await starter.start(at: clock(), in: calendar()))
    // News meanwhile would have it drawn from what's still being read.
    holdsFirstPage = isFirst
    // With nothing to go by, a page would ask for what they've long said yes to.
    if await !isSaid { _ = await soon(answers, within: lockPatience) }
    _ = await soon(parts)
    if isFirst { await readAhead() }
    holdsFirstPage = false
    if isKnown { await letThePageGoFirst() }
    // Nobody waits for it: a disk that's in trouble may be slow to say so.
    if let trouble { Task { await trouble.look() } }
    lookForFriends()
    if await soon(answers, within: lockPatience) == nil {
      Task {
        await answers.value
        await tellPlan()
        replan()
      }
    }
    await tellPlan()
    replan()
  }

  /// Someone tries again, and is told only if it lasts again.
  public func waitAgain() { isStuck = false }

  /// Files that had stopped the app are read once more, at the next `refresh`.
  public func readAgain() async { await starter.readAgain() }

  /// Fills in whatever was still being read. Comes back when it's all in, and calls `stuck` when that
  /// takes too long to say nothing.
  public func fillIn(stuck: @escaping () -> Void = {}) async {
    let late = Task {
      try? await Task.sleep(for: lockPatience)
      guard !Task.isCancelled, !isKnown, !isStuck else { return }
      isStuck = true
      stuck()
    }
    defer { late.cancel() }
    let hadFriends = started.friends != nil
    while let more = await starter.rest(at: clock(), in: calendar()) {
      take(more)
      // Told at once: another part may be read much later, or never.
      hasChanged()
    }
    handOver()
    if !hadFriends { lookForFriends() }
    await readSleep()
    await tellPlan()
    replan()
    // Only what opens next needs it, so no page waits. Its file may never answer.
    let asked = menus
    menus = []
    for menu in asked where await soon(menu, within: lockPatience) == true {
      isFromLockedMenu = true
    }
  }

  /// Only a plan that can be read is told: one that can't would forget it. The look it's told from is
  /// the page's too, unless that made the plan another.
  private func tellPlan() async {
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
  private var toldTimes: (day: Date, last: Date?, first: Date?)?

  /// The calendar's week comes at every look, and is only news when it's another.
  private func isKnown(week command: PlanCommand, on now: Snapshot) -> Bool {
    guard case .calendarWeek = command else { return false }
    let today = now.calendar.startOfDay(for: now.now)
    if let toldWeek, toldWeek == (command, today) { return true }
    toldWeek = (command, today)
    return false
  }
  private var toldWeek: (command: PlanCommand, day: Date)?

  /// Takes in what friends sent and sends what's waiting. Nothing waits for it: it asks a server.
  private func lookForFriends() {
    guard let friends = started.friends?.friends else { return }
    Task {
      let before = friends.now(at: clock())
      await friends.lookAgain(at: clock())
      if friends.now(at: clock()) != before { hasChanged() }
    }
  }

  private func handOver() {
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

  func take(_ new: Started) {
    started = new
    lastLook = nil
    // From here on the lock says it itself.
    if new.lock != nil, !isLockSilent { mayNotLock = false }
    isKnown = !new.reading.contains(.plan)
    // The start has given the lock its time already.
    isStuck = !isKnown && (isStuck || new.reading.contains(.lock))
  }

  func hasChanged() {
    lastLook = nil
    if !holdsFirstPage || starter.firstPage.isUp { changed() }
  }
  /// The same when it's the lock that has.
  func lookAgain() {
    asked = nil
    hasChanged()
  }

  private var holdsFirstPage = false

  /// The last look, while nothing has changed since: the page a tap leads to needs no other.
  private var lastLook: Snapshot?

  /// For a page that's drawn after a tap or because something changed.
  public func snapshotForPage() -> Snapshot {
    let now = recentLook()
    lastLook = now
    saw(now)
    if isKnown, !starter.firstPage.isUp { starter.firstPage.isShown() }
    return now
  }

  func recentLook() -> Snapshot {
    if let lastLook, (0..<1).contains(clock().timeIntervalSince(lastLook.now)) { return lastLook }
    return ownLook()
  }

  public func snapshot() -> Snapshot {
    let now = ownLook()
    saw(now)
    return now
  }

  /// The same for the app itself, with nobody looking.
  func ownLook() -> Snapshot {
    let now = OneLook.during { look() }
    if quiet == .zero { show(now) } else { whenQuiet() }
    return now
  }

  /// For the parts that watch, and at once: nobody is tapping, and the app may be stopped any moment.
  func snapshotForAll() -> Snapshot {
    let now = OneLook.during { look() }
    show(now)
    return now
  }

  func show(_ now: Snapshot) {
    OneLook.during {
      for case let part as any WatchingPart in keepers { part.look(started, now) }
    }
  }

  /// How often everything has been read, for a test: each one is time that a page can't answer in.
  private(set) var looks = 0

  private func look() -> Snapshot {
    looks += 1
    let now = clock()
    let calendar = calendar()
    // With no lock nothing can be promised, so it reads as broken.
    let status =
      (isLockSilent ? nil : started.lock?.status(at: now))
      ?? LockStatus(
        .broken(.filesUnusable), span: nil, apps: 0, unlocksLeft: nil, version: 0,
        hasNoTimerToLock: mayNotLock)
    let lock = started.lock
    let plan = started.plan
    let minute = Int(now.timeIntervalSinceReferenceDate / 60)
    if asked?.status != status || asked?.minute != minute { asked = (status, minute, Asked()) }
    let answers = asked?.answers ?? Asked()
    var snapshot = Snapshot(
      now: now, calendar: calendar, lock: status, usual: lock?.usual(),
      rules: lock?.rules() ?? .init(), daytime: lock?.daytime() ?? [], nights: lock?.nights() ?? [],
      past: past(now, calendar),
      tonight: plan?.tonight(Night(containing: now, in: calendar)),
      offer: plan?.offer(at: now), holdingStill: plan?.holdingStill(at: now),
      planHistory: plan?.history() ?? [], situation: plan?.situation(at: now) ?? .notKnown,
      facts: plan?.facts(at: now) ?? Facts(), sky: sky ?? SkyPlace(of: calendar.timeZone),
      friends: started.friends?.friends.friends(at: now) ?? [],
      myLook: started.friends?.friends.myLook(), allowed: allowed,
      planState: started.planState(at: now),
      deletion: started.deletion,
      // No part, or not yet: that's never "no friends".
      friendsNow: started.friends?.friends.now(at: now) ?? .init(place: .unread, mayWrite: false),
      would: { command in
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

  /// Puts a part's page in `toOpen` when one is due.
  public func openWhatIsDue() {
    let now = recentLook()
    if isFromLockedMenu {
      isFromLockedMenu = false
      toOpen = Self.pageFromLockedMenu(now.lock)
      return
    }
    for part in keepers {
      guard let page = part.due(in: now) else { continue }
      toOpen = page
      return
    }
  }

  /// The app was woken and may show no page. Every part sees how things stand, as it would for one. It
  /// never refreshes, so whoever shows pages goes on hearing them.
  public func wake() async {
    take(await starter.start(at: clock(), in: calendar()))
    while let more = await starter.rest(at: clock(), in: calendar()) { take(more) }
    // First, so that a wake that's cut short still brings another.
    askForLater()
    defer { lastLook = nil }
    guard !started.reading.contains(.plan) else { return await starter.settled() }
    _ = snapshotForAll()
    for part in keepers { await part.settled() }
    await replan(appIsOpen: false)?.value
    await starter.settled()
  }

  private var ears: (any HearingPart)? {
    keepers.lazy.compactMap { $0 as? any HearingPart }.first
  }

  /// The chosen apps, to the lock. False when it didn't take them, so that no page says it did.
  private func hand(_ apps: AppChoice, for id: UUID? = nil) async -> Bool {
    guard started.lock != nil else { return false }
    refusal = nil
    return await send(.lock(.choose(apps, for: id))) && refusal == nil
  }

  private func answer(_ question: SystemQuestion) async -> Bool? {
    for part in keepers {
      if let answer = await part.ask(question) { return answer }
    }
    return await phone.ask(question)
  }

  private var isLocked: Bool? { started.lock?.status(at: clock()).isLocked }

  /// False when no part takes it.
  func send(_ command: AppCommand) async -> Bool {
    // Before and after: a page drawn while the lock is at it mustn't keep an old answer.
    asked = nil
    lastLook = nil
    defer {
      asked = nil
      lastLook = nil
    }
    let now = clock()
    for part in keepers {
      guard let answer = await part.carryOut(command, at: now) else { continue }
      if case .refused(let why) = answer, let state = started.lock?.status(at: now).state {
        refusal = RefusalSaid(why: why, state: state, asked: now, at: clock())
      }
      if answer == .deletionRead {
        await starter.deletionRead(at: now)
        started.deletion = nil
      }
      await started.messages?.messages.heard(command, at: now)
      return true
    }
    var taken = true
    switch command {
    // Only the start may delete: it lets go of every part first.
    case .lock(.deleteEverything):
      // Before the files go, so that nothing writes one again.
      await forgetAll()
      started = await starter.deleteEverything(at: now, in: calendar())
      // A page that was drawn meanwhile may have had them read it all again.
      await forgetAll()
      return true
    // With no lock to ask, or one that doesn't answer, the way out is still there.
    case .lock(let command) where command.goesFirst:
      let answer = await wayOut(command, at: now) { [started] in started.lock }
      if case .refused(let why, let status) = answer {
        refusal = RefusalSaid(why: why, state: status.state, asked: now, at: clock())
      }
    case .lock(let command):
      let answer = await started.lock?.send(command, at: now)
      if case .refused(let why, let status) = answer {
        refusal = RefusalSaid(
          why: why, state: status.state, asked: now, at: clock(),
          setting: command.canFollow ? command : nil)
      } else if refusal?.setting?.isAboutTheSame(as: command) == true {
        refusal = nil
      }
    case .plan(let command):
      // Either may take the calendar's week with it.
      if command == .startOver || command == .forgetEverything {
        (toldWeek, toldTimes) = (nil, nil)
      }
      if case .notApplied(let why) = await started.plan?.send(command, at: now),
        let state = started.lock?.status(at: now).state
      {
        refusal = RefusalSaid(why: why, state: state, asked: now, at: clock())
        // The page that asked is told, so it doesn't close as if it were done.
        if command.endsTheirTimes { taken = false }
      }
    // Whoever sends a gift is told whether it's kept to go: only then is what was paid for given.
    case .friends(let command):
      taken = await started.friends?.friends.send(command, at: now) ?? false
    // Only messages take an answer, and they hear every command below.
    case .answer: break
    // Without messages there's nowhere to write it, and the switch must not move.
    case .turn: taken = started.messages != nil
    case .open(let page): toOpen = page
    // "Try again" on a page: everything is read again.
    case .own(let asked) where asked == Self.tryAgain:
      await readAgain()
      await refresh()
    case .own(let asked)
    where asked == Self.heard && (trouble != nil || started.lostSomething):
      if started.lostSomething {
        started.lostSomething = false
        await starter.sawLost()
      }
      await trouble?.heard(at: now)
    case .own, .window, .evening: taken = false
    }
    // After it's carried out, so that nothing someone asked for waits on this.
    await started.messages?.messages.heard(command, at: now)
    return taken
  }

  private func forgetAll() async {
    (toldWeek, toldTimes, phoneSaid) = (nil, nil, nil)
    for keeper in keepers {
      _ = await soon(Task { await keeper.forget() }, within: forgetPatience)
    }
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

extension PlanCommand {
  /// Ending shifts or Ramadan, which puts the lock's old hours back first.
  fileprivate var endsTheirTimes: Bool {
    self == .set(.shifts, false) || self == .set(.ramadan, false)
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
