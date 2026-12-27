import Foundation
import Messages
import Promises
import StandIns
import Synchronization
import Testing

@testable import Start

private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

/// A Monday, at noon.
private let noon = Date(timeIntervalSince1970: 1_797_872_400)

/// The real messages over the real host, with a pretend list where iPhone keeps what's waiting.
@MainActor struct PlanningTests {
  private let list = Waiting()
  private let messenger: Messenger
  private let start: PretendStart

  private let lock = Evenings()

  init() {
    var phone = Phone()
    phone.seat = .standIn
    phone.planFile = .aPlan
    let messenger = Messenger(
      appName: "Appname", plan: PretendPlan(file: .aPlan), calendar: { calendar })
    let list = list
    self.messenger = messenger
    start = PretendStart(
      phone, standingIn: lock, onDelete: { _ in await list.empty() }, messages: messenger,
      outbox: Postbox(messenger, centre: list))
  }

  private let asked = Asks()

  private func host(_ keepers: [any HostedPart] = []) async -> AppHost {
    let host = AppHost(
      Starter(start), phone: Unasked(), keepers: keepers, sky: .toronto, clock: { noon },
      calendar: { calendar }, later: { asked.count.withLock { $0 += 1 } })
    await host.refresh()
    await host.fillIn()
    await host.leave()
    return host
  }

  private func reminders() async -> [String] {
    await list.pending().filter { $0.contains("lock-reminder") }
  }

  private func faults() async -> [String] {
    await list.pending().filter { $0.hasPrefix("message.cannot-lock.") }
  }

  @Test func aLockThatCanNoLongerLockIsToldToWhoeverIsNotLooking() async {
    let host = await host()
    lock.lose()
    await host.refresh()
    #expect(await faults() == [], "The page says it while they're looking.")

    await host.leave()
    #expect(await faults().count == 1)
    await host.leave()
    await host.wake()
    #expect(await faults().count == 1)
  }

  @Test func aWakeWithNoPageTellsItToo() async {
    lock.lose()
    let host = AppHost(
      Starter(start), phone: Unasked(), keepers: [], sky: .toronto, clock: { noon },
      calendar: { calendar })
    await host.wake()
    #expect(await faults().count == 1)
  }

  @Test func leavingAndEachWakeAskToBeWokenAgain() async {
    let host = await host()
    #expect(asked.count.withLock { $0 } == 1)
    await host.wake()
    #expect(asked.count.withLock { $0 } == 2)
  }

  @Test func nobodyIsWokenBeforeSetupIsFinished() async {
    let host = await host([Unfinished()])
    await host.wake()
    #expect(asked.count.withLock { $0 } == 0)
  }

  @Test func openingPlansTheWeekOnceHoweverOftenItIsAsked() async {
    let host = await host()
    let first = await list.pending()
    #expect(await !reminders().isEmpty)

    async let one: Void = host.leave()
    async let two: Void = host.leave()
    _ = await (one, two)
    let after = await list.pending()
    #expect(after.sorted() == first.sorted())
    #expect(Set(after).count == after.count)
  }

  @Test func aNotificationTurnedOffIsGoneFromWhatIPhoneHolds() async {
    let host = await host()
    #expect(await !reminders().isEmpty)

    _ = await host.carryOut(.send(.turn(message: "reminderBeforeLock", on: false)))
    await host.leave()
    #expect(await reminders() == [])
  }

  @Test func aWidgetsTapPlansAgainBeforeItIsDone() async {
    let host = await host()
    await list.empty()
    await host.carryOut(fromOutside: .turn(message: "cards", on: false))
    #expect(await !reminders().isEmpty)
  }

  @Test func theWeeklyLookBackComesOnSunday() async {
    lock.keep(Self.week)
    _ = await host()
    #expect(await list.pending().contains { $0.contains("weekly-review") })
  }

  @Test func whoeverSetUpBeforeIsCountedFromTheirFirstSavedNight() async {
    lock.keep(Self.week)
    _ = await host()
    #expect(messenger.history.started == Self.week.first?.night)
  }

  @Test func whoeverFinishesSetupTodayIsCountedFromToday() async {
    _ = await host()
    #expect(messenger.history.started == Night(containing: noon, in: calendar))
  }

  @Test func nothingIsPlannedBeforeSetupIsFinished() async {
    _ = await host([Unfinished()])
    #expect(await list.pending() == [])
    #expect(messenger.history.started == nil)
  }

  /// The six nights before today, all locked on time.
  private static let week = (1...6).reversed().map { back in
    NightRecord(
      night: Night(containing: noon, in: calendar).adding(-back, in: calendar), planned: nil,
      start: .onTime, end: .onTime, version: 1)
  }

  @Test func deletingEverythingLeavesNothingPlanned() async {
    let host = await host([Unfinished(after: .lock(.deleteEverything))])
    #expect(await !list.pending().isEmpty)

    _ = await host.carryOut(.send(.lock(.deleteEverything)))
    await host.leave()
    #expect(await list.pending() == [])
  }
}

/// How often the app asked to be woken.
private final class Asks: Sendable {
  let count = Mutex(0)
}

/// Setup, as far as the messages can tell: unfinished from the start, or from when its file goes.
@MainActor private final class Unfinished: HostedPart {
  var changed: () -> Void = {}
  private var isUnfinished: Bool
  private let after: AppCommand?

  init(after: AppCommand? = nil) {
    self.after = after
    isUnfinished = after == nil
  }

  func fill(_ snapshot: inout Snapshot) {}
  func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? { nil }
  func forget() { isUnfinished = true }
  func holdsBackMessages(_ snapshot: Snapshot) -> Bool { isUnfinished }
}

private actor Waiting: NotificationCentre {
  private var held: [String] = []

  func isAllowed() -> Bool { true }
  func add(_ planned: Planned) -> Bool {
    held.append(planned.identifier)
    return true
  }
  func pending() -> [String] { held }
  func remove(_ identifiers: [String]) { held.removeAll { identifiers.contains($0) } }
  func delivered() -> [String] { [] }
  func removeDelivered(_ identifiers: [String]) {}
  func empty() { held = [] }
}

/// Locks every night at 11, and it's open now.
private final class Evenings: LockPart {
  private let isLost = Mutex(false)
  private let saved = Mutex<[NightRecord]>([])

  func keep(_ nights: [NightRecord]) { saved.withLock { $0 = nights } }

  /// Screen Time access is taken away.
  func lose() { isLost.withLock { $0 = true } }

  private var hours: UsualHours { UsualHours(every: .init(lock: .init(23), unlock: .init(7))) }

  func status(at now: Date) -> LockStatus {
    let night = Night(containing: now, in: calendar)
    let span = hours.byWeekday[night.weekday(in: calendar)].flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
    }
    let state: LockState = isLost.withLock { $0 } ? .broken(.accessOff) : .open
    return LockStatus(state, span: span, apps: 3, unlocksLeft: 3, version: 1)
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer { .done(status(at: now)) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { .done(status(at: now)) }
  func nights() -> [NightRecord] { saved.withLock { $0 } }
  func usual() -> UsualHours? { hours }
  func rules() -> NightRules { .init() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}

private struct Unasked: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}
