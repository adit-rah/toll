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
  let trouble: (any TroublePart)?
  let past: (Date, Calendar) -> [PastNight]
  /// Asks iPhone to wake the app some time later.
  let later: () -> Void
  let clock: @MainActor () -> Date
  let calendar: @MainActor () -> Calendar

  var started = Started() { didSet { lastLook = nil } }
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
  var outsideAt: Date? { didSet { lastLook = nil } }
  var asked: (status: LockStatus, minute: Int, answers: Asked)?
  var refusal: RefusalSaid?
  var answeredOffer: PlanOffer.ID?
  /// A page a button asked for, until whoever shows pages has opened it.
  public var toOpen: PageID?
  /// The page a widget's tap asked for, kept until the pages are up.
  var linked: PageID?
  /// The menu on a locked app opened this one, and no page has yet.
  var isFromLockedMenu = false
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
  var lastTap: Tap?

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
  /// The calendar's times and week the plan was last told.
  var toldTimes: (day: Date, last: Date?, first: Date?)?
  var toldWeek: (command: PlanCommand, day: Date)?

  /// The last look, while nothing has changed since: the page a tap leads to needs no other.
  var lastLook: Snapshot?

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
    let status = Look.status(isLockSilent ? nil : started.lock, mayNotLock: mayNotLock, at: now)
    let minute = Int(now.timeIntervalSinceReferenceDate / 60)
    if asked?.status != status || asked?.minute != minute { asked = (status, minute, Asked()) }
    if refusal?.isSaid(at: now, state: status.state) == false { refusal = nil }
    return Look(
      now: now, calendar: calendar, status: status, started: started,
      sky: sky ?? SkyPlace(of: calendar.timeZone), past: past(now, calendar), allowed: allowed,
      healthHasMore: healthHasMore, outsideAt: outsideAt, refusal: refusal, trouble: trouble,
      keepers: keepers, answers: asked?.answers ?? Asked()
    ).snapshot()
  }
}
