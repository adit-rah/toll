import Foundation
import Testing

@testable import TollCore

/// #218: the block screen read no block while a Study block was on. The block screen can't wait on
/// a writer or write, and where its coordinated read is refused it must still read the file, which
/// every writer replaces whole.
struct ShieldReadTests {
  /// 4 to 5 pm every day, anywhere.
  let afternoon = Block(
    id: BlockID("study"), name: "Study", kind: .study, place: nil,
    schedule: .everyDay(TimeWindow(start: time(16), end: time(17))), apps: Data([2]), appCount: 3)

  func clock(_ hour: Int, _ minute: Int = 0) -> CoordinatorTests.FixedClock {
    CoordinatorTests.FixedClock(now: date(2026, 12, 7, hour, minute))
  }

  @Test func aRefusedCoordinatedReadStillReadsTheBlockThatsOn() throws {
    let fakes = CoordinatorTests.Fakes()
    var store = DuskStore(
      url: FileManager.default.temporaryDirectory.appending(
        path: "shield-\(UUID().uuidString).json"))
    let coordinator = Coordinator(store: store, shield: fakes, schedule: fakes, log: fakes)
    coordinator.run(
      .edit,
      [.finishSetup(sleep: sleepBlock(place: nil), home: nil, trialStart: date(2026, 12, 7, 9))],
      clock: clock(15))
    coordinator.run(.edit, [.saveBlock(afternoon)], clock: clock(15, 30))
    coordinator.run(.windowStart, clock: clock(16))
    #expect(fakes.shields.last?.selections == [Data([2])])

    store.coordinatedRead = { _ in .unreadable }
    let state = try #require(store.loadIfReadable())
    let text = ShieldText(
      state: state, block: state.activeBlocks.first, now: date(2026, 12, 7, 16, 27),
      calendar: london)
    #expect(text.title == "Blocked until \(Copy.time(date(2026, 12, 7, 17), in: london))")
    #expect(text.subtitle == "This app is blocked during Study. 3 of 3 pauses left this week.")
    #expect(text.kind == .study)
  }

  @Test func aFileThatsThereButCantBeOpenedIsStillUnreadable() throws {
    var store = DuskStore(
      url: FileManager.default.temporaryDirectory.appending(
        path: "shield-\(UUID().uuidString)", directoryHint: .isDirectory))
    // A folder where the file should be: there, but no data comes out of it.
    try FileManager.default.createDirectory(at: store.url, withIntermediateDirectories: true)
    store.coordinatedRead = { _ in .unreadable }
    #expect(store.loadIfReadable() == nil)
  }
}
