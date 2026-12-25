import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles

struct AllNightsTests {
  private static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
    return calendar
  }()
  private static let first = Night(year: 2026, month: 1, day: 10)
  private static let kept = URL(filePath: "/shared/kept")
  private static let path = "/shared/kept/all-nights.json"

  private static func night(_ number: Int) -> Night { first.adding(number, in: calendar) }
  private static func time(_ number: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    night(number).date(at: TimeOfDay(hour, minute), in: calendar) ?? .distantPast
  }
  /// 11 pm to 7 am.
  private static func record(
    _ number: Int, start: NightRecord.Start = .onTime, end: NightRecord.End = .onTime,
    unlocks: Int = 0, version: Int = 7, why: NightRecord.WhyNotDue? = nil
  ) -> NightRecord {
    NightRecord(
      night: night(number), planned: Span(lock: time(number, 23), unlock: time(number, 7)),
      start: start, end: end, unlocks: unlocks, version: version, whyNotDue: why)
  }
  /// What the lock has in the morning after a night.
  private static func lock(after number: Int) -> [NightRecord] {
    (max(0, number - 39)...number).map { record($0) }
  }
  private static func file(_ disk: PretendDisk) throws -> NightsFile {
    try #require(NightsFile(kept: kept, disk: disk))
  }
  @discardableResult
  private static func open(
    _ file: NightsFile, _ lock: [NightRecord], earlier: [NightRecord]? = [], after number: Int
  ) -> Bool {
    file.fill(from: lock, earlier: { earlier }, at: time(number, 8), in: calendar)
  }

  @Test func everyNightIsKeptPastTheLocksForty() throws {
    let disk = PretendDisk()
    for day in 0..<200 {
      #expect(Self.open(try Self.file(disk), Self.lock(after: day), after: day))
    }
    let all = try #require(try Self.file(disk).read())
    #expect(all.records == (0..<200).map { Self.record($0) })
    let past = all.past(84, at: Self.time(199, 8), in: Self.calendar)
    #expect(past.map(\.night) == (116..<200).map(Self.night))
    #expect(past.allSatisfy { $0.record != nil })
  }

  @Test func openingTwiceWritesNothing() throws {
    let disk = PretendDisk()
    let file = try Self.file(disk)
    Self.open(file, Self.lock(after: 50), earlier: [Self.record(3, version: 0)], after: 50)
    let (before, steps) = (disk.files, disk.steps)
    #expect(Self.open(file, Self.lock(after: 50), earlier: nil, after: 50))
    #expect(disk.files == before && disk.steps == steps)
  }

  /// All of them, however many, and asked for until they've been read.
  @Test func theEarlierAppsNightsComeOver() throws {
    let disk = PretendDisk()
    let file = try Self.file(disk)
    let earlier = (0..<300).map { Self.record($0, version: 0) }
    Self.open(file, Array(earlier.suffix(40)), earlier: nil, after: 300)
    #expect(file.read()?.records.count == 40)
    Self.open(file, Array(earlier.suffix(40)), earlier: earlier, after: 301)
    #expect(file.read()?.records == earlier)
    // They're not read again: by then someone may have deleted them.
    Self.open(file, [], earlier: [Self.record(301)], after: 302)
    #expect(file.read()?.records == earlier)
  }

  @Test func aLongGapIsNotKnownAndNeverNoLock() throws {
    let disk = PretendDisk()
    let file = try Self.file(disk)
    Self.open(file, Self.lock(after: 9), after: 9)
    Self.open(file, Self.lock(after: 99), after: 99)
    let past = try #require(file.read()).past(500, at: Self.time(99, 8), in: Self.calendar)
    #expect(past.map(\.night) == (0..<100).map(Self.night))
    #expect(past.filter { $0.record == nil }.map(\.night) == (10..<60).map(Self.night))
  }

  /// Before the first one there's nothing to know, and tonight isn't past.
  @Test func pastStartsWithTheFirstAndEndsWithTheLastThatsOver() throws {
    var all = AllNights()
    #expect(all.past(84, at: Self.time(5, 8), in: Self.calendar).isEmpty)
    all.add([Self.record(4), Self.record(5)], at: Self.time(5, 8), in: Self.calendar)
    func past(_ hour: Int, _ number: Int) -> [Night] {
      all.past(84, at: Self.time(number, hour), in: Self.calendar).map(\.night)
    }
    #expect(past(8, 5) == [4, 5].map(Self.night))
    #expect(past(22, 6) == [4, 5].map(Self.night))
    #expect(all.past(1, at: Self.time(6, 22), in: Self.calendar).map(\.night) == [Self.night(5)])
    #expect(all.past(0, at: Self.time(6, 22), in: Self.calendar).isEmpty)
  }

  @Test func aNightStillGoingOnIsReplaced() throws {
    var all = AllNights()
    all.add([Self.record(5, end: .onTime, unlocks: 2)], at: Self.time(5, 2), in: Self.calendar)
    #expect(all.past(9, at: Self.time(5, 2), in: Self.calendar).last?.night != Self.night(5))
    let last = Self.record(5, end: .cantTell, unlocks: 1)
    all.add([last], at: Self.time(5, 8), in: Self.calendar)
    #expect(all.records == [last])
    // Now it's over.
    all.add(
      [Self.record(5, start: .cantTell, end: .cantTell)], at: Self.time(6, 8), in: Self.calendar)
    #expect(all.records == [last])
  }

  /// After the lock lost its file it can't tell, or says it wasn't set up. In either order, the one that
  /// knows more is kept.
  @Test func aFinishedNightIsNeverMadePoorer() {
    let rich = Self.record(5, unlocks: 1)
    let poorer = [
      Self.record(5, start: .cantTell, end: .cantTell),
      Self.record(5, start: .notDue, end: .notDue, why: .notSetUp),
      Self.record(5, start: .never, end: .cantTell), Self.record(5, end: .cantTell, unlocks: 3),
      Self.record(5, unlocks: 1, version: 0),
    ]
    for poor in poorer {
      for order in [[rich, poor], [poor, rich], [rich, poor, poor, rich]] {
        var all = AllNights()
        for one in order { all.add([one], at: Self.time(9, 8), in: Self.calendar) }
        #expect(all.records == [rich], "\(poor)")
      }
    }
  }

  @Test func aNightThatHasntBeenIsLeftOut() {
    var all = AllNights()
    all.add([Self.record(5), Self.record(50)], at: Self.time(5, 8), in: Self.calendar)
    #expect(all.records == [Self.record(5)])
  }

  /// Locked, from a newer version, or full: nothing is lost, and it's done the next time.
  @Test func whatCantBeOpenedIsLeftAsItIs() throws {
    let disk = PretendDisk()
    let file = try Self.file(disk)
    Self.open(file, Self.lock(after: 30), after: 30)
    let before = disk.files
    disk.lock(true)
    #expect(!Self.open(file, Self.lock(after: 31), after: 31) && file.read() == nil)
    disk.lock(false)
    disk.set(.full)
    #expect(!Self.open(file, Self.lock(after: 31), after: 31) && disk.files == before)
    disk.set(.none)
    #expect(Self.open(file, Self.lock(after: 31), after: 31))
    #expect(file.read()?.records.count == 32)
    disk.put(#"{"schema":9,"value":{}}"#, at: Self.path)
    #expect(!Self.open(file, Self.lock(after: 32), after: 32) && file.read() == nil)
    #expect(disk.files[Self.path]?.data == Data(#"{"schema":9,"value":{}}"#.utf8))
  }

  /// The phone dies at any step of writing.
  @Test func dyingLosesNothing() throws {
    for step in 1...8 {
      let disk = PretendDisk()
      let file = try Self.file(disk)
      Self.open(file, Self.lock(after: 60), earlier: Self.lock(after: 20), after: 60)
      disk.set(.stopsAt(step))
      Self.open(file, Self.lock(after: 61), after: 61)
      disk.set(.none)
      Self.open(file, Self.lock(after: 61), after: 61)
      #expect(file.read()?.records.count == 62, "step \(step)")
    }
  }

  @Test func aBrokenFileIsKeptAsideAndFilledAgain() throws {
    let disk = PretendDisk()
    disk.put("{\"schema\":1,\"val", at: Self.path)
    let file = try Self.file(disk)
    #expect(Self.open(file, Self.lock(after: 45), earlier: Self.lock(after: 10), after: 45))
    #expect(file.read()?.records.count == 46)
    #expect(disk.files.keys.contains("/shared/kept/all-nights.aside-1.json"))
  }

  @Test func itStaysOutOfBackupsAndGoesWithEverything() {
    #expect(Saved.nights.place == .kept && !Saved.nights.isInBackup)
    #expect(Saved.nights.file.kept == .untilDeleted && !Saved.nights.file.aboutHealth)
    let disk = DeleteTests.full()
    #expect(disk.files[Self.path] != nil)
    #expect(DeleteTests.folders.erase(disk: disk) && disk.files[Self.path] == nil)
  }
}
