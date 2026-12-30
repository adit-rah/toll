import Foundation
import Keeping
import LockMind
import Messages
import PlanEngine
import Promises
import Synchronization

@testable import LockDevice
@testable import LockRules
@testable import SavedFiles
@testable import Start
@testable import StartDevice

/// The lock's own rules on the made-up iPhone, seated where the app seats the real one.
final class SimLock: StartingLock {
  let iPhone: SimPhone
  private let turn = Mutex(())
  /// As `LockHere` does: the app remembers that its own last look couldn't be written down. A timer's
  /// wake is another program, and tells the app nothing.
  private let isUnsaved = Mutex(false)
  private func heard(_ result: LockResult?) {
    isUnsaved.withLock { $0 = result?.status.state == .broken(.filesUnusable) }
  }
  init(_ iPhone: SimPhone) { (self.iPhone, lastBook) = (iPhone, LastBook(iPhone.used)) }

  private var known: PhoneLock.Known {
    var known = PhoneLock.Known()
    known.phone = "this"
    known.ticks = Ticks(boot: "one", seconds: iPhone.state.withLock { $0.ticks })
    known.access = iPhone.allows ? .allowed : .off
    return known
  }
  private let lastBook: LastBook
  private var run: LockRun<PhoneLock> {
    LockRun(PhoneLock(iPhone, iPhone, in: iPhone.calendar, known), in: iPhone.calendar)
  }
  /// What a page reads. As `LockHere` does, it goes by the app's own last look and asks Screen Time nothing.
  private var page: LockRun<PhoneLock> {
    var known = known
    known.isForPage = true
    return LockRun(
      PhoneLock(iPhone, iPhone, in: iPhone.calendar, known, lastBook: lastBook), in: iPhone.calendar
    )
  }
  /// Keeps how the app's look left the phone, for the pages.
  private func noting(_ look: () -> LockResult?) -> LockResult? {
    let opened = iPhone.used.times
    lastBook.lookBegins()
    let result = look()
    lastBook.lookEnds(
      result.map {
        .init(book: $0.saved, isShut: $0.isShut, timers: $0.book.timerNames, opened: opened)
      })
    return result
  }
  private let hears = Mutex<(@Sendable () -> Void)?>(nil)
  func whenChanged(_ hears: @escaping @Sendable () -> Void) { self.hears.withLock { $0 = hears } }

  private let behind = DispatchQueue(label: "asked behind a page")
  /// The phone is asked behind every page, no page waits for it, and it hears when it was wrong.
  private func askBehind(_ said: LockStatus, at now: Date) {
    guard lastBook.isWanted() else { return }
    let ask: @Sendable () -> Void = { [self] in
      while lastBook.isStillWanted() {
        guard let quiet = lastBook.quiet else { continue }
        let opened = iPhone.used.times
        let read = lock.peek()
        let seen = LastBook.Seen(
          book: read.known, isShut: lock.isShut(among: read.shields, for: read.known ?? LockBook()),
          timers: lock.runningTimers(), opened: opened)
        lastBook.saw(seen, since: quiet)
        if page.status(at: now) != said { hears.withLock { $0 }?() }
      }
    }
    // Where nothing takes time it's over at once, so that a life goes the same way every time.
    if iPhone.pace.withLock({
      $0.speed == .atOnce && $0.stuck.isEmpty && $0.goesOn == nil && !$0.isHeld
    }) {
      ask()
    } else {
      behind.async(execute: ask)
    }
  }
  private var lock: PhoneLock { PhoneLock(iPhone, iPhone, in: iPhone.calendar, .init()) }

  var isFirstTime: Bool { lock.peek().isFirst }
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    let seed = LockSeed(start, nights: nights, count: { _ in nil })
    let first = LockStart(usual: seed.usual, apps: seed.apps, nights: seed.nights)
    turn.withLock { _ in _ = noting { run.begin(with: first, id: UUID(), at: now) } }
  }
  func look(at now: Date) async { _ = await wake(nil, at: now) }

  /// As `LockHere` does, the clock is read once it's this one's turn, and the phone's own seconds say how
  /// long that took.
  private func wake(_ command: LockCommand?, at tap: Date) async -> LockAnswer? {
    let heard = iPhone.state.withLock { $0 }
    let ago = max(0, heard.clock?.timeIntervalSince(tap) ?? 0)
    return turn.withLock { _ -> LockAnswer? in
      iPhone.takeTime(.lockWait)
      let state = iPhone.state.withLock { $0 }
      let waited = ago + state.ticks - heard.ticks
      let now = state.clock ?? tap + waited
      let asked = abs(now.timeIntervalSince(tap) - waited) < 1 ? tap : now - waited
      let lock = PhoneLock(
        iPhone, iPhone, in: iPhone.calendar, known, lastBook: lastBook, clock: { now })
      let run = LockRun(lock, in: iPhone.calendar, asked: asked)
      let result = noting { run.wake(.app, command, id: UUID(), at: now) }
      self.heard(result)
      return result?.answer
    }
  }
  func wake(_ wake: LockWake, at now: Date) {
    turn.withLock { _ in _ = run.wake(wake, id: UUID(), at: now) }
  }
  /// As `LockHere` does when iPhone says they came to a place or left it.
  func seen(_ places: [UUID: Bool], at now: Date) async {
    turn.withLock { _ in
      var known = known
      known.places = places
      let lock = PhoneLock(iPhone, iPhone, in: iPhone.calendar, known)
      heard(noting { LockRun(lock, in: iPhone.calendar).wake(.place, id: UUID(), at: now) })
    }
  }
  func status(at now: Date) -> LockStatus {
    let status = page.status(at: now)
    defer { askBehind(status, at: now) }
    return isUnsaved.withLock { $0 } && !status.isLocked ? status.unsaved : status
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    let answer = await wake(command, at: now)
    return answer ?? .refused(.readOnly, status(at: now))
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    return page.would(command, id: UUID(), at: now)
  }
  var book: LockBook {
    if case .book(let book, _) = lock.peek() { book } else { LockBook() }
  }
  func inMind() -> (any LockInMind)? { BookInMind(book, in: iPhone.calendar) }
  func nights() -> [NightRecord] { book.nights }
  func usual() -> UsualHours? { book.usual }
  func rules() -> NightRules { book.rules }
  func daytime() -> [DaytimeLock] { book.daytime }
  func places() -> [SavedPlace] { book.places }
  func openEverything() {
    iPhone.used.again()
    run.openAll()
  }
}

/// iPhone's list of notifications.
struct SimCentre: NotificationCentre {
  let iPhone: SimPhone
  func isAllowed() async -> Bool { !iPhone.refuses }
  func add(_ planned: Planned) async -> Bool {
    iPhone.set {
      $0.notifications.append(planned.identifier)
      $0.sent[planned.identifier] = (planned.at, "\(planned.message.message)")
    }
    return true
  }
  func pending() async -> [String] { iPhone.state.withLock { $0.notifications } }
  func remove(_ identifiers: [String]) async {
    iPhone.set { $0.notifications.removeAll(where: identifiers.contains) }
  }
  func delivered() async -> [String] { [] }
  func removeDelivered(_ identifiers: [String]) async {}
}

/// The app's start, with the real lock, plan and messages on the made-up iPhone.
struct SimStart: StartingPhone {
  let iPhone: SimPhone
  let lockPart: SimLock
  /// Everything that doesn't matter here.
  let rest: PretendStart
  /// The files as the app has them.
  let gates: Gates
  let behind = Behind()
  let files: BehindFiles
  /// In place of the file of what was asked of the lock.
  var note: (any Storing<LockAsked>)?

  init(_ iPhone: SimPhone, rest: PretendStart) {
    self.iPhone = iPhone
    lockPart = SimLock(iPhone)
    self.rest = rest
    let gates = Gates(disk: iPhone) { false }
    self.gates = gates
    files = BehindFiles(gates.files, behind) { gates.now.waiting.door }
  }

  func readFilesAhead() { files.readAhead() }
  func settled() async { await behind.settled() }
  func holdAnswers() { behind.hold(BehindFiles.answers) }
  func letAnswersGo() { behind.letGo(BehindFiles.answers) }
  func whenUnsaved(_ hear: @escaping @Sendable () -> Void) { behind.whenUnsaved(hear) }
  func saveWhatWaits() async {
    gates.now.waiting.tryAgain()
    files.tryAgain()
  }
  var asked: (any Storing<LockAsked>)? {
    note ?? gates.files.open(.lockAsked, in: iPhone.folder, format: Format())
  }

  var said: (any Storing<PhoneSaid>)? {
    gates.files.open(.phoneSaid, in: iPhone.folder, format: Format(new: PhoneSaid()))
  }
  var openedBefore: String? { iPhone.state.withLock { $0.openedBefore } }
  var openedLast: String? { "2" }

  func prepareFolders() async -> Bool { true }
  func finishDeletion(at now: Date) async -> EraseResult? { nil }
  func lock() async -> LockSeat? { .real(lockPart) }
  func openEverything() async { lockPart.openEverything() }
  /// The app's own way out, on a thread of its own as there.
  func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async -> Date? {
    let (iPhone, lock) = (iPhone, lockPart)
    let clock: @Sendable () -> Date = { iPhone.state.withLock { $0.clock } ?? now }
    return await withCheckedContinuation { waiting in
      Thread.detachNewThread {
        let out = BareWayOut(
          iPhone, clock: clock, disk: { iPhone },
          look: { Thread.detachNewThread { lock.wake(.place, at: clock()) } },
          wait: { _ in }, forget: { iPhone.used.again() })
        waiting.resume(returning: out.open(at: now, in: calendar, way).locksAgain)
      }
    }
  }
  func deleteEverything(at now: Date) async -> EraseResult? { nil }
  func readAgain() async {}
  func letGo() async {}
  /// The one file a new iPhone gets from a backup, written and read as the app does.
  private var backedUp: SettingsFile? { SettingsFile(shared: iPhone.folder, disk: iPhone) }
  func settings() async -> SettingsCopy? { backedUp?.read() }
  /// Through the file's own form, so this builds whether or not the copy has the field yet.
  func keepJustTheLock(_ on: Bool) async {
    guard let held = backedUp?.read(), let data = try? JSONEncoder().encode(held),
      var fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { return }
    fields["justTheLock"] = on
    guard let changed = try? JSONSerialization.data(withJSONObject: fields),
      let copy = try? JSONDecoder().decode(SettingsCopy.self, from: changed)
    else { return }
    backedUp?.keep(copy)
  }
  func keepSettings(of lock: any LockPart) async {
    backedUp?.keep(
      SettingsCopy(
        usual: lock.usual(), rules: lock.rules(), daytime: lock.daytime(), phone: iPhone.mark))
  }
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {}
  func isLost() async -> Bool { await rest.isLost() }
  func setLost(_ isLost: Bool) async { await rest.setLost(isLost) }
  func readEarlierNights(in calendar: Calendar) async -> [NightRecord]? {
    await rest.readEarlierNights(in: calendar)
  }
  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
    await rest.readEarlier(in: calendar)
  }
  func stopEarlierPlaces() async {}
  func clearEarlier() async {}
  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
    let iPhone = iPhone
    // The app's own reader of plan.json.
    return GatedPlan(kept: iPhone.folder, gate: gates.now, disk: iPhone, files: files).map {
      Planner(store: $0, lock: lock, calendar: { iPhone.calendar })
    }
  }
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    let iPhone = iPhone
    // Read and saved as the app does it.
    guard
      let store = files.open(.messages, in: iPhone.folder, format: Format(new: History()))
    else { return nil }
    let history: History
    switch store.read() {
    case .value(let kept), .part(let kept, _): history = kept
    case .nothing, .unreadable: history = History()
    case .shut, .newer: return nil
    }
    let messenger = Messenger(
      appName: "App", plan: plan, history: history, calendar: { iPhone.calendar },
      save: { _ = store.write($0) })
    return MessageParts(
      messages: messenger, outbox: Postbox(messenger, centre: SimCentre(iPhone: iPhone)))
  }
  func friends() async -> FriendParts? { await rest.friends() }
}
