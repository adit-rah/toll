import Alarm
import Foundation
import Pages
import Promises
import SavedFiles
import StandIns
import Start
import StartKeepers
import Synchronization
import Testing

@testable import BadNightPages

/// What someone chose about their alarm reaches iPhone and outlives the app, and what iPhone says
/// reaches the pages.
@MainActor struct AlarmKeeperTests {
  private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  private let phone = HeldAlarms()
  private let friday = Night(year: 2026, month: 12, day: 25)
  private var evening: Snapshot {
    Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20), night: friday)
  }

  private func keeper(_ disk: any Disk = PhoneDisk()) -> AlarmKeeper {
    AlarmKeeper(PartContext(kept: folder, disk: disk, alarms: phone))
  }

  /// Reads the pages' snapshot until iPhone has nothing new to say, as the app does.
  private func settled(_ keeper: AlarmKeeper, _ start: Snapshot? = nil) async -> Snapshot {
    var shown = start ?? evening
    let times = Mutex(0)
    keeper.changed = { times.withLock { $0 += 1 } }
    var seen = -1
    while seen != times.withLock({ $0 }) {
      seen = times.withLock { $0 }
      shown = start ?? evening
      keeper.fill(&shown)
      let asked = phone.asked.withLock { $0.count }
      for _ in 0..<2000 where phone.asked.withLock({ $0.count }) == asked { await Task.yield() }
      for _ in 0..<50 { await Task.yield() }
    }
    return shown
  }

  @Test func aChangedSaturdayReachesIPhoneAndOutlivesTheApp() async throws {
    defer { try? FileManager.default.removeItem(at: folder) }
    let first = keeper()
    let command = try #require(AlarmCommand.once(friday, TimeOfDay(8)).sent)
    #expect(await first.carryOut(command, at: evening.now) == .done)
    _ = await settled(first)
    #expect(phone.asked.withLock { $0.last?.own[.alarm]?.once?.time } == TimeOfDay(8))

    var later = evening
    keeper().fill(&later)
    #expect(later.own[.alarm]?.once == .init(friday, TimeOfDay(8), chosen: evening.now))
  }

  @Test func thePagesHearWhatIPhoneHoldsAndThenItIsQuiet() async {
    let ring = evening.now.addingTimeInterval(3600)
    phone.answer.withLock { $0 = AlarmsHeld(rings: [ring]) }
    var start = evening
    start.allowed[.alarms] = false
    let shown = await settled(keeper(), start)
    #expect(shown.facts.value(.alarmsHeld, at: shown.now)?.rings == [ring])
    // They turned alarms on in Settings, where the app isn't told.
    #expect(shown.allowed[.alarms] == true)
    #expect(phone.asked.withLock { $0.count } <= 3)
  }

  /// The page says "iPhone didn't set this one" only once iPhone was asked after the tap.
  @Test func aChoiceThatChangesNothingIsStillAnswered() async throws {
    let keeper = keeper()
    _ = await settled(keeper)
    let command = try #require(AlarmCommand.weekends(TimeOfDay(8)).sent)
    _ = await keeper.carryOut(command, at: evening.now)
    var after = evening
    after = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 21), night: friday)
    let shown = await settled(keeper, after)
    #expect(try #require(shown.facts[.alarmsHeld]).asOf > evening.now)
  }

  /// The voice keeps quiet around it, and iPhone's list has lost it by then.
  @Test func theOneThatRingsIsStillTheClosest() async {
    let keeper = keeper()
    let (ring, next) = (evening.now.addingTimeInterval(30), evening.now.addingTimeInterval(86_400))
    phone.answer.withLock { $0 = AlarmsHeld(rings: [ring, next]) }
    _ = await settled(keeper)
    phone.answer.withLock { $0 = AlarmsHeld(rings: [next]) }
    let during = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 21), night: friday)
    _ = await settled(keeper, during)
    #expect(keeper.ring(near: during.now) == ring)
    #expect(keeper.ring(near: next.addingTimeInterval(-60)) == next)
  }

  /// Someone stops an alarm and no page is on screen.
  @Test func wokenWithNoPageTheAlarmsAreMatched() async throws {
    var made = Phone()
    made.seat = .standIn
    let (keeper, now) = (keeper(), evening.now)
    let host = AppHost(
      Starter(PretendStart(made)), phone: Silently(), keepers: [keeper], sky: .toronto,
      clock: { now }, calendar: { .current })
    await host.wake()
    #expect(phone.asked.withLock { $0.last?.now } == now)
  }

  @Test func theTimeItselfGoesOnToThePlan() async {
    let keeper = keeper()
    let command = AppCommand.plan(.setLine(.alarm, TimeOfDay(7), ends: nil))
    #expect(await keeper.carryOut(command, at: evening.now) == nil)
    #expect(await keeper.carryOut(.lock(.imUp), at: evening.now) == nil)
    #expect(await keeper.carryOut(.evening(.nap(minutes: 20)), at: evening.now) == .done)
  }

  /// Weekends at 8:00 am are in a file that can't be read. Without them iPhone would be told 7:00 am.
  @Test func whileTheFileIsShutIPhoneKeepsTheAlarmsItHas() async throws {
    defer { try? FileManager.default.removeItem(at: folder) }
    let weekends = try #require(AlarmCommand.weekends(TimeOfDay(8)).sent)
    let once = try #require(AlarmCommand.once(friday, nil).sent)
    _ = await keeper().carryOut(weekends, at: evening.now)

    let disk = ShutDisk()
    disk.shut.withLock { $0 = true }
    let later = keeper(disk)
    _ = await later.carryOut(once, at: evening.now)
    var shown = evening
    later.fill(&shown)
    for _ in 0..<200 { await Task.yield() }
    #expect(phone.asked.withLock { $0.isEmpty })

    disk.shut.withLock { $0 = false }
    _ = await settled(later)
    let told = phone.asked.withLock { $0.last?.own[.alarm] }
    #expect(told?.weekend == TimeOfDay(8))
    #expect(told?.once?.night == friday)
  }

  @Test func deletingEverythingTakesTheAlarmsAndRemembersNothing() async throws {
    let keeper = keeper()
    let command = try #require(AlarmCommand.weekends(TimeOfDay(8)).sent)
    _ = await keeper.carryOut(command, at: evening.now)
    _ = await settled(keeper)
    try? FileManager.default.removeItem(at: folder)
    await keeper.forget()
    #expect(phone.deleted.withLock { $0 } == [evening.now])
    var shown = evening
    keeper.write(into: &shown.own)
    #expect(shown.own[.alarm] == nil)
  }

  @Test func aBadNightIsRememberedUntilItIsOver() throws {
    defer { try? FileManager.default.removeItem(at: folder) }
    let context = PartContext(kept: folder)
    let day = RoughDay(night: friday, onHomeScreen: true, said: evening.now)
    func send(_ steps: [PageStep]) {
      let keeper = RoughDayKeeper(context)
      for case .send(.own(let command)) in steps { keeper.carryOut(command) }
    }
    func kept() -> RoughDay? {
      var own = OwnState()
      RoughDayKeeper(context).write(into: &own)
      return own[.roughDay]
    }
    send(day.sent())
    #expect(kept() == day)
    send(RoughDay.over())
    #expect(kept() == nil)
  }
}

private final class HeldAlarms: AlarmPart {
  let answer = Mutex(AlarmsHeld(rings: []))
  let asked = Mutex<[Snapshot]>([])
  let deleted = Mutex<[Date]>([])

  func update(for snapshot: Snapshot) async -> AlarmsHeld {
    asked.withLock { $0.append(snapshot) }
    return answer.withLock { $0 }
  }
  func deleteAll(at now: Date) async -> Bool {
    deleted.withLock { $0.append(now) }
    return true
  }
}
