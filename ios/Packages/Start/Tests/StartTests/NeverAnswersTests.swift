import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

/// The lock's 3 seconds, and room for a busy machine.
private let limit = Duration.seconds(5)

/// An iPhone where one file never answers. The app opens all the same, and takes the silence neither
/// for "there's nothing" nor for leave to write.
@Suite struct NeverAnswersTests {
  @Test(arguments: Step.allCases) func theAppOpensAndOffersAWayOut(_ step: Step) async {
    let phone = StuckStart(at: step)
    let starter = Starter(phone)
    let app = await soon(
      Task { await starter.start(at: now, in: calendar) }, within: limit)
    #expect(app != nil, "it still waits for \(step)")
    let locksAgain = await starter.openAnyway(.unlock(.urgent), at: now, in: calendar)
    #expect(phone.pretend.asked.contains("open anyway") && locksAgain == now + 300)
    phone.answer()
  }

  /// What came before could still be there, so nothing may begin without it.
  @Test(arguments: Step.beforeTheLockBegins) func nothingBeginsOnAGuess(_ step: Step) async {
    let phone = StuckStart(at: step)
    let starter = Starter(phone)
    let app = await soon(
      Task { await starter.start(at: now, in: calendar) }, within: limit)
    #expect(phone.pretend.phone.began == nil)
    #expect(phone.pretend.phone.oldReminders)
    #expect(app?.maySetUp != true, "it offers to set up over what it hasn't read")
    phone.answer()
  }

  /// The answer comes after the page did: the next return to the front goes on from there.
  @Test(arguments: Step.beforeTheLockBegins) func aLateAnswerIsStillUsed(_ step: Step) async {
    let phone = StuckStart(at: step)
    let starter = Starter(phone)
    let first = Task { await starter.start(at: now, in: calendar) }
    _ = await soon(first, within: limit)
    phone.answer()
    _ = await first.value
    let app = await starter.start(at: now, in: calendar)
    #expect(app.lock != nil && !app.off.contains(.lock))
    guard case .earlier? = phone.pretend.phone.began else {
      Issue.record("it began with \(String(describing: phone.pretend.phone.began))")
      return
    }
  }

  /// What's being erased is never read or begun again meanwhile, however long it takes.
  @Test func nothingBeginsWhileADeletionIsUnderWay() async {
    let phone = StuckStart(at: nil, Phone(erasing: [.files]), deletionSticks: true)
    let starter = Starter(phone)
    let start = Task { await starter.start(at: now, in: calendar) }
    let early = await soon(start, within: limit)
    #expect(phone.pretend.phone.began == nil && !phone.pretend.asked.contains("lock"))
    #expect(early?.maySetUp != true)
    phone.answer()
    // The start has answered already, so it's what comes next that waits for the end of it.
    _ = await starter.rest(at: now, in: calendar)
    #expect(phone.pretend.phone.erasing.isEmpty)
    #expect(phone.pretend.asked.filter { $0 == "deletion" }.count == 1)
  }

  /// Apps are still opened by hand meanwhile, and it's finished once, not twice.
  @Test func aDeletionThatTakesLongHoldsNothingBack() async throws {
    let phone = StuckStart(at: nil, Phone(erasing: [.files]), deletionSticks: true)
    let starter = Starter(phone)
    let app = try #require(
      await soon(Task { await starter.start(at: now, in: calendar) }, within: limit))
    #expect(app.lock == nil && !app.maySetUp && app.deletion == nil && app.off.isEmpty)
    #expect(app.planState(at: now) == .reading)
    phone.answer()
    let done = try #require(await starter.rest(at: now, in: calendar))
    #expect(done.lock != nil && done.reading.isEmpty)
    #expect(phone.pretend.asked.filter { $0 == "deletion" }.count == 1)
  }

  /// Friends never answer. The plan that was only slow still gets to the page.
  @Test func oneThatNeverAnswersHidesNoOther() async throws {
    let plan = Gate()
    var slow = Phone()
    slow.planWaits = plan
    slow.planFile = .aPlan
    let phone = StuckStart(at: .friends, slow)
    let starter = Starter(phone)
    let first = await starter.start(at: now, in: calendar)
    #expect(first.reading.isSuperset(of: [.plan, .friends]))
    let rest = Task { await starter.rest(at: now, in: calendar) }
    plan.open()
    let more = try #require(await soon(rest, within: limit))
    #expect(more?.plan != nil && more?.reading.contains(.plan) == false)
    #expect(more?.reading.contains(.friends) == true)
    phone.answer()
  }

  /// Nobody knows whether something was lost, so nothing says that it was, and nothing forgets it.
  @Test func silenceAboutALossSaysNothing() async {
    var lost = Phone()
    lost.lost = true
    let phone = StuckStart(at: .isLost, lost)
    let starter = Starter(phone)
    #expect(!(await starter.start(at: now, in: calendar)).off.contains(.handOver))
    #expect(phone.pretend.phone.lost)
    phone.answer()
    #expect(await starter.start(at: now, in: calendar).off.contains(.handOver))
  }

  /// What waited is tried again on coming back, with the parts that are already in on the page.
  @Test func savingAgainHoldsNothingBack() async throws {
    let phone = StuckStart(at: .saving)
    let starter = Starter(phone)
    _ = await starter.start(at: now, in: calendar)
    #expect(!phone.pretend.asked.contains("save again"))
    for _ in 1...2 {
      let app = try #require(
        await soon(Task { await starter.start(at: now, in: calendar) }, within: limit))
      #expect(app.plan != nil && app.reading.isEmpty)
    }
    phone.answer()
    _ = await starter.start(at: now, in: calendar)
    #expect(phone.pretend.asked.filter { $0 == "save again" }.count == 1)
  }

  enum Step: CaseIterable, Sendable {
    case folders, lock, settings, earlier, earlierNights, isLost, places, clear, keepSettings
    case saving, keepNights, plan, messages, friends

    static let beforeTheLockBegins: [Step] = [.lock, .settings, .earlier, .earlierNights]
  }
}

/// The pretend phone, with one step that says nothing until it's told to.
private final class StuckStart: StartingPhone {
  typealias Step = NeverAnswersTests.Step

  let pretend: PretendStart
  private let step: Step?
  private let deletionSticks: Bool
  private let gate = Gate()

  init(at step: Step?, _ phone: Phone = Phone(), deletionSticks: Bool = false) {
    pretend = PretendStart(phone)
    self.step = step
    self.deletionSticks = deletionSticks
  }

  /// From now on everything answers.
  func answer() { gate.open() }

  private func reach(_ step: Step) async { if step == self.step { await gate.wait() } }

  func prepareFolders() async -> Bool {
    await reach(.folders)
    return await pretend.prepareFolders()
  }
  func finishDeletion(at now: Date) async -> EraseResult? {
    if deletionSticks { await gate.wait() }
    return await pretend.finishDeletion(at: now)
  }
  func lock() async -> LockSeat? {
    await reach(.lock)
    return await pretend.lock()
  }
  func settings() async -> SettingsCopy? {
    await reach(.settings)
    return await pretend.settings()
  }
  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
    await reach(.earlier)
    return await pretend.readEarlier(in: calendar)
  }
  func readEarlierNights(in calendar: Calendar) async -> [NightRecord]? {
    await reach(.earlierNights)
    return await pretend.readEarlierNights(in: calendar)
  }
  func isLost() async -> Bool {
    await reach(.isLost)
    return await pretend.isLost()
  }
  func stopEarlierPlaces() async {
    await reach(.places)
    await pretend.stopEarlierPlaces()
  }
  func clearEarlier() async {
    await reach(.clear)
    await pretend.clearEarlier()
  }
  func keepSettings(of lock: any LockPart) async {
    await reach(.keepSettings)
    await pretend.keepSettings(of: lock)
  }
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {
    await reach(.keepNights)
    await pretend.keepNights(of: lock, at: now, in: calendar)
  }
  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
    await reach(.plan)
    return await pretend.plan(lock: lock, keeps: keeps)
  }
  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    await reach(.messages)
    return await pretend.messages(plan: plan, keeps: keeps)
  }
  func friends() async -> FriendParts? {
    await reach(.friends)
    return await pretend.friends()
  }
  func saveWhatWaits() async {
    await reach(.saving)
    await pretend.saveWhatWaits()
  }
  func setLost(_ isLost: Bool) async { await pretend.setLost(isLost) }
  func openEverything() async { await pretend.openEverything() }
  func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async -> Date? {
    await pretend.openAnyway(way, at: now, in: calendar)
  }
  func letGo() async { await pretend.letGo() }
  func deleteEverything(at now: Date) async -> EraseResult? {
    await pretend.deleteEverything(at: now)
  }
}
