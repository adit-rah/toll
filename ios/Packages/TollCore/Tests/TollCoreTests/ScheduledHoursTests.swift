import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// `windows.json` follows the saved state, inside its lock, with the days each window starts on,
/// and a wake that can't read takes it with DeviceActivity's names (D149, following D130).
struct ScheduledHoursTests {
  typealias Fakes = CoordinatorTests.Fakes
  typealias FixedClock = CoordinatorTests.FixedClock
  let nineToFive = TimeWindow(start: time(9), end: time(17))

  func file() -> WindowsFile {
    WindowsFile(
      url: FileManager.default.temporaryDirectory.appending(
        path: "windows-\(UUID().uuidString).json"))
  }

  /// Set up with Study, 9 to 5 on weekdays at the library, on a Tuesday afternoon.
  func withStudy(failing: Bool = false) -> (Coordinator<DuskState>, Fakes) {
    let (coordinator, fakes, _) = CoordinatorTests().make()
    fakes.failWindows = failing
    coordinator.run(
      .edit,
      [
        .finishSetup(sleep: sleepBlock(), home: homePlace, trialStart: date(2026, 11, 17, 15)),
        .savePlace(libraryPlace), .saveBlock(studyBlock()),
      ], clock: FixedClock(now: date(2026, 11, 17, 15)))
    return (coordinator, fakes)
  }

  /// The ticket's first case: a block added and its start failing. The file has it all the same,
  /// since it follows the state, not DeviceActivity.
  @Test func aStartThatFailsStillKeepsTheNewHours() {
    let (_, fakes) = withStudy(failing: true)
    #expect(fakes.windows.isEmpty)
    #expect(fakes.file?.windows == [nineToFive, TimeWindow(start: time(22), end: time(7))])
  }
}
