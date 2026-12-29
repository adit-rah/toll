import Foundation
import PlanEngine
import PlanEngineDevice
import Promises
import SavedFiles
import SetupPages
import StartKeepers
import Testing

@testable import Start

private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

/// The phone on a real folder, with its Keychain not answering. The rest is pretend.
private struct FolderPhone: StartingPhone {
  let root: URL
  private let rest = PretendStart()
  private var kept: URL { root.appending(path: "kept") }
  private var earlier: EarlierFolder { EarlierFolder(shared: root) }

  func prepareFolders() async -> Bool { Folders(shared: root).prepare() }
  func finishDeletion(at now: Date) async -> EraseResult? { nil }
  func lock() async -> LockSeat? { .real(MadeLock(calendar, in: root)) }
  func openEverything() async {}
  func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async -> Date? { nil }
  func deleteEverything(at now: Date) async -> EraseResult? { nil }
  func letGo() async {}
  func settings() async -> SettingsCopy? { SettingsFile(shared: root)?.read() }
  func keepSettings(of lock: any LockPart) async {
    SettingsFile(shared: root)?.keep(
      SettingsCopy(usual: lock.usual(), rules: lock.rules(), daytime: lock.daytime(), phone: nil))
  }
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {
    NightsFile(kept: kept)?.fill(
      from: lock.nights(), earlier: { earlier.nights(copies: nil, in: calendar) }, at: now,
      in: calendar)
  }
  func isLost() async -> Bool { false }
  func setLost(_ isLost: Bool) async {}
  func readEarlierNights(in calendar: Calendar) async -> [NightRecord]? {
    earlier.nights(copies: nil, in: calendar)
  }
  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
    earlier.read(copies: nil, in: calendar)
  }
  func stopEarlierPlaces() async {}
  func clearEarlier() async {}
  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
    Planner(store: PlanFile(folder: kept), lock: lock, calendar: { calendar })
  }
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    await rest.messages(plan: plan, keeps: keeps)
  }
  func friends() async -> FriendParts? { await rest.friends() }
}

/// One thing that can't be read costs that thing, and neither the lock nor setup.
@MainActor struct ShutFileTests {
  /// 23:30 on a December evening, inside the usual hours.
  private static let now = Date(timeIntervalSince1970: 1_798_259_400)
  private let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)

  /// Not the lock's own book, which is the lock. Nor the earlier app's `state.json`, below.
  nonisolated private static let others = [
    "kept/lock-beside.json", "kept/lock-spare.json", "kept/setup.json", "kept/health.json",
    "kept/night.json", "kept/all-nights.json", "kept/plan.json", "kept/messages.json",
    "kept/upkeep.json", "settings.json", "nights.jsonl", "old-lock-ended",
  ]

  /// A folder stands where the file would be: it's there, and can't be read.
  private func shut(_ name: String) throws {
    let url = root.appending(path: name)
    try? FileManager.default.removeItem(at: url)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
  }

  private func opened() async -> (LockState?, [PageID]) {
    let app = await Starter(FolderPhone(root: root)).start(at: Self.now, in: calendar)
    var own = OwnState()
    SetupKeeper(kept: root.appending(path: "kept")).write(into: &own)
    let status = app.lock?.status(at: Self.now)
    let snapshot = Snapshot(
      now: Self.now, calendar: calendar,
      lock: status ?? LockStatus(.open, span: nil, apps: 0, unlocksLeft: nil, version: 0),
      usual: app.lock?.usual(), sky: .toronto, own: own)
    return (status?.state, Setup.unfinished(snapshot))
  }

  private func isLocked(_ state: LockState?) -> Bool {
    if case .locked = state { true } else { false }
  }

  @Test(arguments: others)
  func aNewPhoneStillGetsSetup(_ name: String) async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    try shut(name)
    let (state, pages) = await opened()
    // `lock-spare.json` is the lock's own copy: if it's there and shut, there may have been a lock,
    // and it asks for the apps again.
    let fresh: LockState =
      name == "kept/lock-spare.json" ? .broken(.appsGone) : .notSetUp(.times)
    #expect(state == fresh)
    #expect(pages == [.setup])
  }

  @Test(arguments: others + ["state.json"])
  func tonightsLockStays(_ name: String) async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let lock = MadeLock(calendar, in: root)
    let noon = Self.now.addingTimeInterval(-11.5 * 3600)
    await lock.begin(with: .nothing, nights: [], at: noon)
    let hours = UsualHours(every: .init(lock: TimeOfDay(23, 0), unlock: TimeOfDay(7, 0)))
    _ = await lock.send(.setUsual(hours), at: noon)
    await lock.look(at: Self.now)
    #expect(isLocked(lock.status(at: Self.now).state))
    try shut(name)
    let (state, pages) = await opened()
    #expect(isLocked(state))
    #expect(pages == [])
  }

  /// The one that does stop a lock that has nothing yet: apps may be shut by the earlier app, and a
  /// lock begins only once, so beginning without that file would drop its apps and times for good.
  @Test func theEarlierAppsOwnFileIsWaitedFor() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    try shut("state.json")
    #expect(await opened().0 == nil)
  }
}
