import Foundation
import Testing

@testable import TollCore

/// `windows.json` follows the saved state, inside its lock, with the days each window starts on,
/// and a wake that can't read takes it with DeviceActivity's names (D149, following D130).
struct ScheduledHoursTests {
  typealias Fakes = CoordinatorTests.Fakes
  typealias FixedClock = CoordinatorTests.FixedClock

  /// Sleep 10:30 pm to 7 am on school nights and 11:30 pm to 9 am on Fridays and Saturdays.
  let weekend = TimeWindow(start: time(23, 30), end: time(9))
  var twoNights: WeeklySchedule {
    WeeklySchedule(rules: [
      .init(days: Weekday.schoolNights, window: usual),
      .init(days: Weekday.weekendNights, window: weekend),
    ])
  }
  let nineToFive = TimeWindow(start: time(9), end: time(17))

  func file() -> WindowsFile {
    WindowsFile(
      url: FileManager.default.temporaryDirectory.appending(
        path: "windows-\(UUID().uuidString).json"))
  }

  /// A wake before the first unlock: DeviceActivity's window names (nil: it listed no activity)
  /// and the file.
  func unreadable(names: [TimeWindow]?, file: WeeklySchedule?) -> (Coordinator, Fakes) {
    let fakes = Fakes()
    fakes.registered = names
    fakes.file = file
    return (
      Coordinator(store: NightEndTests.Unreadable(), shield: fakes, schedule: fakes, log: fakes),
      fakes
    )
  }

  /// Written beside the state without data protection, read whole or not at all.
  @Test func theFileRoundTripsWithItsDays() throws {
    let file = file()
    #expect(file.read() == nil)
    try file.write(twoNights)
    #expect(file.read() == twoNights)
    try file.write(WeeklySchedule(rules: []))
    #expect(file.read() == WeeklySchedule(rules: []))
  }

  /// Kept when they change, and left alone when they don't, as after most saves.
  @Test func keepWritesOnlyAChange() throws {
    let file = file()
    file.keep(twoNights, hold: nil)
    #expect(file.read() == twoNights)
    var json = try #require(
      try JSONSerialization.jsonObject(with: Data(contentsOf: file.url)) as? [String: Any])
    json["mark"] = 1
    try JSONSerialization.data(withJSONObject: json).write(to: file.url)
    file.keep(twoNights, hold: nil)
    let after = try JSONSerialization.jsonObject(with: Data(contentsOf: file.url))
    #expect((after as? [String: Any])?["mark"] != nil)
    file.keep(.everyDay(usual), hold: nil)
    #expect(file.read() == .everyDay(usual))
  }

  /// Hours that can't be written leave no file: unknown, which never lifts, rather than an old
  /// list without a block that's on.
  @Test func keepThatCantWriteLeavesNoFile() throws {
    let file = file()
    try FileManager.default.createDirectory(
      at: file.url.appending(path: "in-the-way"), withIntermediateDirectories: true)
    var failures: [String] = []
    file.keep(twoNights, hold: nil) { failures.append($0) }
    #expect(failures.count == 1)
    #expect(!FileManager.default.fileExists(atPath: file.url.path))
    #expect(file.read() == nil)
    file.keep(twoNights, hold: nil)
    #expect(file.read() == twoNights)
  }

  /// A build from before keeps reading `windows`; a file it wrote has no days, so every day.
  @Test func aFileWithoutDaysHoldsEveryDay() throws {
    let file = file()
    try file.write(twoNights)
    var json = try #require(
      try JSONSerialization.jsonObject(with: Data(contentsOf: file.url)) as? [String: Any])
    #expect((json["windows"] as? [Any])?.count == 2)
    json["rules"] = nil
    try JSONSerialization.data(withJSONObject: json).write(to: file.url)
    #expect(file.read() == .registered(names: [usual, weekend], file: nil))
  }

  /// A day dropped would lift a block that's on: anything not whole is unknown.
  @Test func aFileReadInPartIsUnknown() throws {
    let file = file()
    let window = #"{"start":"22:30","end":"07:00"}"#
    try Data(#"{"windows":[\#(window)],"rules":[{"days":[1],"window":\#(window)}]}"#.utf8)
      .write(to: file.url)
    #expect(file.read() == WeeklySchedule(rules: [.init(days: [.monday], window: usual)]))
    for broken in [
      #"{"windows":[{"start":"22:30"}]}"#,
      "not json",
      #"{"windows":[\#(window)],"rules":[{"days":[1,9],"window":\#(window)}]}"#,
      #"{"windows":[\#(window)],"rules":[{"days":[],"window":\#(window)}]}"#,
      #"{"windows":[\#(window)],"rules":[]}"#,
      #"{"windows":[],"rules":[{"days":[1],"window":\#(window)}]}"#,
    ] {
      try Data(broken.utf8).write(to: file.url)
      #expect(file.read() == nil, "\(broken)")
    }
  }

  /// Blocks sharing hours share a schedule, on every day any of them starts it; a block switched
  /// off adds none. The windows are reconcile's as before.
  @Test func blocksSharingHoursShareTheirDays() {
    var work = studyBlock()
    work.id = BlockID("work")
    work.schedule = WeeklySchedule(rules: [.init(days: [.saturday], window: nineToFive)])
    var off = studyBlock()
    off.id = BlockID("off")
    off.isOn = false
    off.schedule = .everyDay(TimeWindow(start: time(12), end: time(13)))
    var sleep = sleepBlock()
    sleep.schedule = twoNights
    let blocks = [sleep, studyBlock(), work, off]
    let hours = WeeklySchedule.scheduled(blocks)
    #expect(
      hours.rules == [
        .init(days: Weekday.weekdays.union([.saturday]), window: nineToFive),
        .init(days: Weekday.schoolNights, window: usual),
        .init(days: Weekday.weekendNights, window: weekend),
      ])
    #expect(Engine.scheduledWindows(blocks) == hours.windows)
  }

  /// Every window either names, the file's with its days and a name it lacks every day. With no
  /// activity listed the file answers alone; with neither, unknown.
  @Test func theNamesAndTheFileTogether() {
    #expect(
      WeeklySchedule.registered(names: [usual, nineToFive], file: twoNights)?.rules == [
        .init(days: Weekday.all, window: nineToFive),
        .init(days: Weekday.schoolNights, window: usual),
        .init(days: Weekday.weekendNights, window: weekend),
      ])
    #expect(WeeklySchedule.registered(names: nil, file: twoNights) == twoNights)
    #expect(WeeklySchedule.registered(names: [usual], file: nil) == .everyDay(usual))
    #expect(WeeklySchedule.registered(names: [], file: nil) == WeeklySchedule(rules: []))
    #expect(WeeklySchedule.registered(names: nil, file: nil) == nil)
  }

  /// The review's case: a start failed after the night's old schedule was stopped, then a
  /// restart. DeviceActivity lists the noon wake but no night; the file has the night, so a
  /// Saturday wake inside it keeps the shield.
  @Test func aNightTheNamesLackHoldsByTheFile() {
    let (coordinator, fakes) = unreadable(names: [], file: twoNights)
    coordinator.run(.sweepEnd, clock: FixedClock(now: date(2026, 11, 21, 8)))
    #expect(fakes.shields.isEmpty)
    let (namesAlone, lifted) = unreadable(names: [], file: nil)
    namesAlone.run(.sweepEnd, clock: FixedClock(now: date(2026, 11, 21, 8)))
    #expect(lifted.shields == [.off])
  }

  /// The ticket's case: a weekday morning before the first unlock. The weekend night's hours hold
  /// 7:01 by the clock, but it didn't start last night, so the shield comes down at the night's
  /// end, not at 9. By the names and the file, or the file alone.
  @Test func aWeekendNightDoesntHoldOnAWeekdayMorning() {
    for names in [[usual, weekend], nil] {
      let (coordinator, fakes) = unreadable(names: names, file: twoNights)
      coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
      #expect(fakes.shields == [.off])
    }
    // Without the days, as with no file, it stays until the weekend window's end.
    let (everyDay, held) = unreadable(names: [usual, weekend], file: nil)
    everyDay.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
    #expect(held.shields.isEmpty)
  }

  /// Begun last night, whichever day it is now: Saturday and Sunday mornings hold until 9, and
  /// Monday's and Friday's, after a school night, lift at 7.
  @Test func aNightHoldsByTheDayItStarted() {
    for (day, holds) in [(21, true), (22, true), (23, false), (20, false)] {
      let (coordinator, fakes) = unreadable(names: [usual, weekend], file: twoNights)
      coordinator.run(.sweepStart, clock: FixedClock(now: date(2026, 11, day, 7, 1)))
      #expect(fakes.shields.isEmpty == holds, "day \(day)")
    }
  }

  /// Unknown hours still never lift (D130).
  @Test func unknownHoursNeverLift() {
    let (coordinator, fakes) = unreadable(names: nil, file: nil)
    coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
    #expect(fakes.shields.isEmpty)
  }

  /// Set up with Study, 9 to 5 on weekdays at the library, on a Tuesday afternoon.
  func withStudy(failing: Bool = false) -> (Coordinator, Fakes) {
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

  /// Saturday added to Study's hours changes no schedule, since they repeat every day, but the
  /// file's days follow.
  @Test func daysAloneChangedAreKept() {
    let (coordinator, fakes) = withStudy()
    var study = studyBlock()
    study.schedule = WeeklySchedule(rules: [
      .init(days: Weekday.weekdays.union([.saturday]), window: nineToFive)
    ])
    coordinator.run(.edit, [.saveBlock(study)], clock: FixedClock(now: date(2026, 11, 17, 18)))
    #expect(fakes.windows.count == 1)
    #expect(
      fakes.file?.rules.first == .init(days: study.schedule.rules[0].days, window: nineToFive))
  }

  /// An edit held while Study is on reaches the file when it applies, at Study's end.
  @Test func aHeldEditsDaysAreKeptWhenItApplies() {
    let (coordinator, fakes) = withStudy()
    coordinator.run(
      .arrived, [.presence(libraryPlace.id, Presence(isInside: true, at: date(2026, 11, 18, 10)))],
      clock: FixedClock(now: date(2026, 11, 18, 10)))
    var study = studyBlock()
    study.schedule = WeeklySchedule(rules: [.init(days: Weekday.all, window: nineToFive)])
    coordinator.run(.edit, [.saveBlock(study)], clock: FixedClock(now: date(2026, 11, 18, 11)))
    #expect(fakes.file?.rules.first?.days == Weekday.weekdays)
    coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 17)))
    #expect(fakes.file?.rules.first == .init(days: Weekday.all, window: nineToFive))
  }

  /// A state only read (a newer build's file) keeps nothing: what it would say wasn't saved.
  @Test func aStateOnlyReadKeepsNothing() {
    struct ReadOnly: StatePort {
      func load() -> DuskState { DuskState() }
      func update<T>(
        _ body: (inout DuskState, StateAccess) -> T, written: (T, StateAccess) -> Void
      ) -> Stored<T>? {
        var state = setUp()
        let value = body(&state, .readOnly)
        written(value, .readOnly)
        return Stored(value: value, access: .readOnly)
      }
    }
    let fakes = Fakes()
    let coordinator = Coordinator(store: ReadOnly(), shield: fakes, schedule: fakes, log: fakes)
    coordinator.run(.launch, clock: FixedClock(now: date(2026, 11, 17, 15)))
    #expect(fakes.kept.isEmpty)
    #expect(fakes.shields.count == 1)
  }
}
