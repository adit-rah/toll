import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles

/// What each job does, and that being killed at any step of it loses nothing and does nothing twice.
struct JobsTests {
  private static let folders = Folders(
    shared: URL(filePath: "/shared"), own: URL(filePath: "/own"))
  private static let nights = "/shared/kept/all-nights.json"
  private static let now = Date(timeIntervalSince1970: 1_798_200_000)
  private static func day(_ days: Double) -> Date { now.addingTimeInterval(days * 86400) }
  private static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }()
  /// To its end, or until the phone dies.
  private static func finish(_ job: some Job, at now: Date = now, first: Date = now) -> Went {
    for _ in 0..<1000 {
      let went = job.next(at: JobTime(now: now, first: first))
      if went != .more { return went }
    }
    Issue.record("it never ends")
    return .more
  }

  // MARK: Today's shape

  private static let year: AllNights = {
    let first = Night(year: 2025, month: 12, day: 1)
    var all = AllNights()
    all.add(
      (0..<365).map { number in
        let night = first.adding(number, in: calendar)
        return NightRecord(
          night: night,
          planned: night.span(lock: TimeOfDay(23), unlock: TimeOfDay(7), in: calendar),
          start: .late(minutes: 2), end: .onTime, unlocks: 1, version: 7)
      }, at: now, in: calendar)
    return all
  }()
  /// A version from before, which called the nights something else.
  private static func older() throws -> Data {
    let json = String(decoding: try Format<AllNights>().encode(year), as: UTF8.self)
    return Data(json.replacingOccurrences(of: #""records""#, with: #""nights""#).utf8)
  }
  private static let format = Format<AllNights>(
    schema: 2,
    steps: [
      1: { old in
        var new = old
        new["records"] = new.removeValue(forKey: "nights")
        return new
      }
    ])

  @Test func aYearOfNightsMovesHoweverOftenTheAppIsKilled() throws {
    let older = try Self.older()
    for step in 1...12 {
      let disk = PretendDisk()
      disk.put(String(decoding: older, as: UTF8.self), at: Self.nights)
      let store = try #require(
        SavedStore(.nights, in: Self.folders.kept, format: Self.format, disk: disk))
      let job = TodaysShape([store])
      // Killed at one step after another, each time a bit further.
      for later in stride(from: step, through: 12, by: step) {
        disk.set(.stopsAt(later))
        _ = Self.finish(job)
        disk.set(.none)
        #expect(store.read().value == Self.year)
        #expect(disk.files.values.contains { $0.data == older })
      }
      #expect(Self.finish(job) == .done)
      #expect(store.read().value == Self.year)
      #expect(
        disk.files.keys.sorted() == ["/shared/kept/all-nights.aside-1.json", Self.nights])
      // Nothing is left to do, and nothing is written.
      disk.set(.none)
      #expect(Self.finish(job) == .done && disk.steps == 0)
    }
  }

  /// Written now, an answer that's gone would look like one that was never given.
  @Test func aBrokenFileIsLeftToThePartItBelongsTo() throws {
    let disk = PretendDisk()
    let format = Format<Sample>(schema: 2, steps: [1: { $0 }], new: Sample(words: []))
    let store = try StoreTests.store(disk, .plan, format)
    disk.put(
      #"{"schema":1,"value":{"count":"two","words":["a"]}}"#, at: "/shared/kept/plan.json")
    let before = disk.files
    #expect(Self.finish(TodaysShape([store])) == .done && disk.files == before)
  }

  @Test func onAFullDiskTheOtherFilesStillGetTheirTurn() throws {
    let disk = PretendDisk()
    let format = Format<Sample>(schema: 2, steps: [1: { $0 }])
    let store = try StoreTests.store(disk, .plan, format)
    disk.put(#"{"schema":1,"value":{"count":2,"words":[]}}"#, at: "/shared/kept/plan.json")
    disk.set(.full)
    #expect(Self.finish(TodaysShape([store])) == .notNow)
    #expect(store.read().value?.count == 2)
  }

  // MARK: Leftovers

  @Test func whatsKeptAsideGoesAfterSixtyDays() throws {
    let disk = PretendDisk()
    disk.pass(to: Self.now)
    for name in [
      "kept/plan.json", "kept/plan.aside-1.json", "kept/plan.json.new", "kept/plan.json.trying",
      "kept/lock.json", "kept/lock.aside-1.json", "kept/lock.json.new", "settings.aside-2.json",
      "state.json", "somebody-elses", "kept/plan.txt",
    ] {
      try disk.put(
        Data(), at: Self.folders.shared.appending(path: name), opens: .always, inBackup: false)
    }
    let all = Set(disk.files.keys)
    let job = Leftovers(folders: Self.folders, disk: disk)
    #expect(Self.finish(job, at: Self.day(0.5)) == .done && Set(disk.files.keys) == all)
    #expect(Self.finish(job, at: Self.day(2)) == .done)
    #expect(all.subtracting(disk.files.keys) == ["/shared/kept/plan.json.new"])
    #expect(Self.finish(job, at: Self.day(59)) == .done && disk.files.count == all.count - 1)
    #expect(Self.finish(job, at: Self.day(61)) == .done)
    #expect(
      all.subtracting(disk.files.keys) == [
        "/shared/kept/plan.json.new", "/shared/kept/plan.aside-1.json",
        "/shared/kept/plan.json.trying", "/shared/settings.aside-2.json",
      ])
  }

  @Test func oneThatWontGoDoesntHoldUpTheRest() throws {
    let disk = PretendDisk()
    for number in 1...3 { disk.put("", at: "/shared/kept/plan.aside-\(number).json") }
    disk.stick(["/shared/kept/plan.aside-1.json"])
    #expect(Self.finish(Leftovers(folders: Self.folders, disk: disk)) == .notNow)
    #expect(disk.files.keys.sorted() == ["/shared/kept/plan.aside-1.json"])
  }

  // MARK: The earlier app's files

  private static func earlier(nights: Int = 3, came: Int = 3) throws -> PretendDisk {
    let disk = PretendDisk()
    disk.put(#"{"schema":15,"minReader":4,"blocks":[]}"#, at: "/shared/state.json")
    let first = Night(year: 2026, month: 9, day: 1)
    func record(_ number: Int) -> NightRecord {
      NightRecord(
        night: first.adding(number, in: calendar), planned: nil, start: .onTime, end: .onTime,
        version: 0)
    }
    let lines = (0..<nights).map {
      #"{"night":"2026-09-0\#($0 + 1)","record":1,"rev":0,"lock_held":true}"#
    }
    disk.put(lines.joined(separator: "\n"), at: "/shared/nights.jsonl")
    for name in ["model.json", "windows.json", "tokens.json"] {
      disk.put("{}", at: "/shared/" + name)
    }
    disk.put("{}", at: "/own/Library/Application Support/setup-draft.json")
    let file = try #require(NightsFile(kept: folders.kept, disk: disk))
    file.fill(from: [], earlier: { (0..<came).map(record) }, at: now, in: calendar)
    return disk
  }
  private static func gone(_ disk: PretendDisk, hasLock: Bool = true) -> EarlierGone {
    EarlierGone(folders: folders, calendar: calendar, disk: disk, hasLock: { hasLock })
  }

  @Test func theEarlierAppsFilesGoOnceEverythingHasCome() throws {
    let disk = try Self.earlier()
    let before = disk.files
    #expect(Self.finish(Self.gone(disk), at: Self.day(59)) == .done && disk.files == before)
    #expect(Self.finish(Self.gone(disk), at: Self.day(61)) == .done)
    #expect(disk.files.keys.sorted() == [Self.nights])
  }

  /// What's looked at to know that goes last, so one that's cut off goes on.
  @Test func killedAnywhereItGoesOn() throws {
    for step in 1...8 {
      let disk = try Self.earlier()
      disk.set(.stopsAt(step))
      _ = Self.finish(Self.gone(disk), at: Self.day(61))
      disk.set(.none)
      #expect(Self.finish(Self.gone(disk), at: Self.day(61)) == .done)
      #expect(disk.files.keys.sorted() == [Self.nights])
    }
  }

  @Test func theyStayWhenItCantBeShown() throws {
    let noLock = try Self.earlier()
    let missing = try Self.earlier(came: 2)
    let broken = try Self.earlier()
    broken.put("{", at: "/shared/state.json")
    let locked = try Self.earlier()
    locked.lock(true)
    for (disk, hasLock) in [(noLock, false), (missing, true), (broken, true), (locked, true)] {
      let before = disk.files
      #expect(Self.finish(Self.gone(disk, hasLock: hasLock), at: Self.day(61)) == .notNow)
      #expect(disk.files == before)
    }
  }
}
