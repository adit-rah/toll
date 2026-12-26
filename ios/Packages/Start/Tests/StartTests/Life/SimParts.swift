import Foundation
import Messages
import PlanEngine
import PlanEngineDevice
import Promises
import Synchronization

@testable import LockDevice
@testable import LockRules
@testable import SavedFiles
@testable import Start

/// The lock's own rules on the made-up iPhone, seated where the app seats the real one.
final class SimLock: StartingLock {
  let iPhone: SimPhone
  private let turn = Mutex(())
  init(_ iPhone: SimPhone) { self.iPhone = iPhone }

  private var known: PhoneLock.Known {
    var known = PhoneLock.Known()
    known.phone = "this"
    known.ticks = Ticks(boot: "one", seconds: iPhone.state.withLock { $0.ticks })
    known.access = iPhone.allows ? .allowed : .off
    return known
  }
  private var run: LockRun<PhoneLock> {
    LockRun(PhoneLock(iPhone, iPhone, in: iPhone.calendar, known), in: iPhone.calendar)
  }
  private var lock: PhoneLock { PhoneLock(iPhone, iPhone, in: iPhone.calendar, .init()) }

  var isFirstTime: Bool { lock.peek().isFirst }
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    let seed = LockSeed(start, nights: nights, count: { _ in nil })
    turn.withLock { _ in
      _ = run.begin(
        with: LockStart(usual: seed.usual, apps: seed.apps, nights: seed.nights), id: UUID(),
        at: now
      )
    }
  }
  func look(at now: Date) async { wake(.app, at: now) }
  func wake(_ wake: LockWake, at now: Date) {
    turn.withLock { _ in _ = run.wake(wake, id: UUID(), at: now) }
  }
  func status(at now: Date) -> LockStatus { run.status(at: now) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    let answer = turn.withLock { _ in run.wake(.app, command, id: UUID(), at: now)?.answer }
    return answer ?? .refused(.readOnly, status(at: now))
  }
  private var book: LockBook {
    if case .book(let book, _) = lock.peek() { book } else { LockBook() }
  }
  func nights() -> [NightRecord] { book.nights }
  func usual() -> UsualHours? { book.usual }
  func rules() -> NightRules { book.rules }
  func daytime() -> [DaytimeLock] { book.daytime }
  func places() -> [SavedPlace] { book.places }
  func openEverything() { run.openAll() }
}

/// The plan's file, which a full phone can't write.
struct SimPlanStore: PlanStore {
  let iPhone: SimPhone
  private var file: PlanFile { PlanFile(folder: iPhone.folder) }
  func read() -> PlanStored { file.read() }
  func write(_ data: Data) { if !iPhone.isFull { file.write(data) } }
  func write(_ contents: PlanContents) -> Bool {
    iPhone.isFull ? false : file.write(contents)
  }
  func delete() { file.delete() }
}

/// iPhone's list of notifications.
struct SimCentre: NotificationCentre {
  let iPhone: SimPhone
  func isAllowed() async -> Bool { true }
  func add(_ planned: Planned) async -> Bool {
    iPhone.set { $0.notifications.append(planned.identifier) }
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

  init(_ iPhone: SimPhone, rest: PretendStart) {
    self.iPhone = iPhone
    lockPart = SimLock(iPhone)
    self.rest = rest
  }

  func prepareFolders() async -> Bool { true }
  func finishDeletion(at now: Date) async -> EraseResult? { nil }
  func lock() async -> LockSeat? { .real(lockPart) }
  func openEverything() async { lockPart.openEverything() }
  func deleteEverything(at now: Date) async -> EraseResult? { nil }
  func readAgain() async {}
  func letGo() async {}
  func settings() async -> SettingsCopy? { await rest.settings() }
  func keepSettings(of lock: any LockPart) async {}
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
    return Planner(store: SimPlanStore(iPhone: iPhone), lock: lock, calendar: { iPhone.calendar })
  }
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    let iPhone = iPhone
    // Read and saved as the app does it.
    guard
      let store = SavedStore(
        .messages, in: iPhone.folder, format: Format(new: History()), disk: iPhone)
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
