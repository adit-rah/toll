import Foundation
import Testing

@testable import TollCore

/// `windows.json` keeps the days each window starts on, and changes so that a failure part way
/// never leaves it short (D149, following D130).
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

  func unreadable(_ hours: WeeklySchedule?) -> (Coordinator, Fakes) {
    let fakes = Fakes()
    fakes.registeredDays = hours
    if hours == nil { fakes.registered = nil }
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

  /// The ticket's case: a block added, the night moved, and a start that fails. The file keeps
  /// the old hours and gains the new, so a wake that can't read the state lifts neither.
  @Test func aStartThatFailsLeavesTheOldAndTheNew() throws {
    let file = file()
    try file.write(twoNights)
    let earlier = TimeWindow(start: time(22), end: time(7))
    let new = WeeklySchedule.merged([
      .init(days: Weekday.schoolNights, window: earlier),
      .init(days: Weekday.weekendNights, window: weekend),
      .init(days: Weekday.weekdays, window: nineToFive),
    ])
    var seen: WeeklySchedule?
    #expect(throws: CancellationError.self) {
      try file.change(to: new) {
        seen = file.read()
        throw CancellationError()
      }
    }
    // Wide before anything starts, and still wide after.
    #expect(seen?.windows == [nineToFive, earlier, usual, weekend])
    #expect(file.read() == .union(twoNights, new))
    // Once every start goes through, only the new hours.
    try file.change(to: new) {}
    #expect(file.read() == new)
  }

  /// A day taken away goes only once the schedules have changed.
  @Test func aDayTakenAwayGoesAfter() throws {
    let file = file()
    try file.write(twoNights)
    let fewer = WeeklySchedule(rules: [
      .init(days: [.monday], window: usual), .init(days: Weekday.weekendNights, window: weekend),
    ])
    try file.change(to: fewer) { #expect(file.read() == twoNights) }
    #expect(file.read() == fewer)
  }

  /// A widening that can't be written leaves no file: unknown, which never lifts, rather than an
  /// old list without the new block. A failed start then leaves it so.
  @Test func aWideningThatFailsLeavesNoFile() throws {
    let file = file()
    try FileManager.default.createDirectory(
      at: file.url.appending(path: "in-the-way"), withIntermediateDirectories: true)
    var failures = 0
    try? file.change(to: twoNights, failed: { _ in failures += 1 }) {
      #expect(!FileManager.default.fileExists(atPath: file.url.path))
      throw CancellationError()
    }
    #expect(failures == 1)
    #expect(file.read() == nil)
    try file.change(to: twoNights) {}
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
    #expect(file.read() == .registered(windows: [usual, weekend], days: nil))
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

  /// While the schedules change, the file holds both: every window either has, every day either
  /// starts it.
  @Test func theUnionKeepsEveryWindowAndDay() {
    let saturdays = WeeklySchedule(rules: [.init(days: [.saturday], window: nineToFive)])
    let union = WeeklySchedule.union(twoNights, saturdays)
    #expect(union.windows == [nineToFive, usual, weekend])
    let weekdays = WeeklySchedule(rules: [.init(days: Weekday.weekdays, window: nineToFive)])
    #expect(
      WeeklySchedule.union(saturdays, weekdays).rules
        == [.init(days: Weekday.weekdays.union([.saturday]), window: nineToFive)])
    #expect(WeeklySchedule.union(WeeklySchedule(rules: []), twoNights) == twoNights)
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

  /// DeviceActivity's names have no days: each takes the file's, and holds every day when the
  /// file lacks it or can't be read.
  @Test func theNamesTakeTheFilesDays() {
    let names = [usual, weekend, nineToFive]
    #expect(
      WeeklySchedule.registered(windows: names, days: twoNights).rules == [
        .init(days: Weekday.all, window: nineToFive),
        .init(days: Weekday.schoolNights, window: usual),
        .init(days: Weekday.weekendNights, window: weekend),
      ])
    #expect(
      WeeklySchedule.registered(windows: names, days: nil)
        == WeeklySchedule.merged(names.map { .init(days: Weekday.all, window: $0) }))
  }

  /// The ticket's case: a weekday morning before the first unlock. The weekend night's hours hold
  /// 7:01 by the clock, but it didn't start last night, so the shield comes down at the night's
  /// end, not at 9.
  @Test func aWeekendNightDoesntHoldOnAWeekdayMorning() {
    let (coordinator, fakes) = unreadable(twoNights)
    coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
    #expect(fakes.shields == [.off])
    // Without the days, as from a file before D149, it stays until the weekend window's end.
    let (everyDay, held) = unreadable(.registered(windows: twoNights.windows, days: nil))
    everyDay.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
    #expect(held.shields.isEmpty)
  }

  /// Begun last night, whichever day it is now: Saturday and Sunday mornings hold until 9, and
  /// Monday's, after a school night, lifts at 7.
  @Test func aNightHoldsByTheDayItStarted() {
    for (day, holds) in [(21, true), (22, true), (23, false), (20, false)] {
      let (coordinator, fakes) = unreadable(twoNights)
      coordinator.run(.sweepStart, clock: FixedClock(now: date(2026, 11, day, 7, 1)))
      #expect(fakes.shields.isEmpty == holds, "day \(day)")
    }
    let (late, fakes) = unreadable(twoNights)
    late.run(.sweepEnd, clock: FixedClock(now: date(2026, 11, 21, 8, 59)))
    #expect(fakes.shields.isEmpty)
  }

  /// Set up with Study, 9 to 5 on weekdays at the library, on a Tuesday afternoon.
  func withStudy() -> (Coordinator, Fakes) {
    let (coordinator, fakes, _) = CoordinatorTests().make()
    coordinator.run(
      .edit,
      [
        .finishSetup(sleep: sleepBlock(), home: homePlace, trialStart: date(2026, 11, 17, 15)),
        .savePlace(libraryPlace), .saveBlock(studyBlock()),
      ], clock: FixedClock(now: date(2026, 11, 17, 15)))
    return (coordinator, fakes)
  }

  /// Saturday added to Study's hours changes no schedule, since they repeat every day, but the
  /// file's days must follow: handed over though the windows are the same.
  @Test func daysAloneChangedAreHandedOver() {
    let (coordinator, fakes) = withStudy()
    var study = studyBlock()
    study.schedule = WeeklySchedule(rules: [
      .init(days: Weekday.weekdays.union([.saturday]), window: nineToFive)
    ])
    coordinator.run(.edit, [.saveBlock(study)], clock: FixedClock(now: date(2026, 11, 17, 18)))
    #expect(fakes.windows.count == 2 && fakes.windows[0] == fakes.windows[1])
    #expect(
      fakes.hours.last?.rules.first == .init(days: study.schedule.rules[0].days, window: nineToFive)
    )
    // Nothing changed: a monitor wake hands nothing over.
    coordinator.run(.sweepStart, clock: FixedClock(now: date(2026, 11, 17, 18, 1)))
    #expect(fakes.hours.count == 2)
  }

  /// An edit held while Study is on goes over when it applies, at Study's end.
  @Test func aHeldEditsDaysGoOverWhenItApplies() {
    let (coordinator, fakes) = withStudy()
    coordinator.run(
      .arrived, [.presence(libraryPlace.id, Presence(isInside: true, at: date(2026, 11, 18, 10)))],
      clock: FixedClock(now: date(2026, 11, 18, 10)))
    var study = studyBlock()
    study.schedule = WeeklySchedule(rules: [.init(days: Weekday.all, window: nineToFive)])
    coordinator.run(.edit, [.saveBlock(study)], clock: FixedClock(now: date(2026, 11, 18, 11)))
    #expect(fakes.hours.count == 1)
    coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 17)))
    #expect(fakes.hours.count == 2)
    #expect(fakes.hours.last?.rules.first == .init(days: Weekday.all, window: nineToFive))
  }

  /// Unknown hours still never lift (D130).
  @Test func unknownHoursNeverLift() {
    let (coordinator, fakes) = unreadable(nil)
    coordinator.run(.windowEnd, clock: FixedClock(now: date(2026, 11, 18, 7, 1)))
    #expect(fakes.shields.isEmpty)
  }
}
