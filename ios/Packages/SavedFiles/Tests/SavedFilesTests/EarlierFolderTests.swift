import EarlierFiles
import Foundation
import Promises
import Testing

@testable import SavedFiles

struct EarlierFolderTests {
  static let state = "/shared/state.json"
  static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }()
  static let night = """
    {"night":"2026-11-10","planned_bedtime":"2026-11-10T22:30:00Z",\
    "planned_wake":"2026-11-11T07:00:00Z","block_start":"2026-11-10T22:30:00Z",\
    "block_end":"2026-11-11T07:00:00Z"}
    """

  private func read(_ disk: PretendDisk) -> EarlierFolder.Found {
    EarlierFolder(shared: DeleteTests.shared, disk: disk).read(in: Self.calendar)
  }

  @Test func readingChangesNothing() {
    let disk = PretendDisk()
    #expect(read(disk) == .nothing)
    disk.put("{\"schema\":15,\"minReader\":4,\"blocks\":[]}", at: Self.state)
    disk.put("", at: "/shared/old-lock-ended")
    let before = disk.files
    guard case .app(let app, wasEnded: true) = read(disk) else {
      Issue.record("it wasn't read")
      return
    }
    #expect(!app.isSetUp)
    #expect(disk.files == before && disk.steps == 0)
  }

  @Test func aBrokenFileStillGivesTheTimes() {
    let disk = PretendDisk()
    disk.put("{\"schema\":15,", at: Self.state)
    #expect(read(disk) == .unreadable(usual: nil, wasEnded: false))
    disk.put(Self.night, at: "/shared/nights.jsonl")
    let hours = UsualHours(every: .init(lock: TimeOfDay(22, 30), unlock: TimeOfDay(7)))
    #expect(read(disk) == .unreadable(usual: hours, wasEnded: false))
  }

  @Test func aLockedPhoneSaysNotYet() {
    let disk = PretendDisk()
    disk.put("{}", at: Self.state)
    disk.put(Self.night, at: "/shared/nights.jsonl")
    disk.lock(true)
    let folder = EarlierFolder(shared: DeleteTests.shared, disk: disk)
    #expect(folder.read(in: Self.calendar) == .shut)
    #expect(folder.nights(copies: [], in: Self.calendar) == nil)
    disk.lock(false)
    #expect(folder.nights(copies: ["junk"], in: Self.calendar)?.count == 1)
  }

  /// A new iPhone gets the times and rules, and is asked for its apps.
  @Test func anotherPhoneForgetsTheLockAndTheApps() throws {
    let sample = Scan.ios.appending(
      path: "Packages/SavedFiles/Tests/EarlierFilesTests/Samples/v15.json")
    guard case .app(let app) = EarlierReading(try Data(contentsOf: sample)) else {
      Issue.record("it wasn't read")
      return
    }
    let night = Night(year: 2026, month: 11, day: 17)
    let now = try #require(night.date(at: TimeOfDay(23, 5), in: Self.calendar))
    let here = app.handOver(at: now, in: Self.calendar)
    #expect(here.night != nil && here.opened != nil && here.chosen.apps.data != nil)
    let there = app.forgettingThePhone().handOver(at: now, in: Self.calendar)
    #expect(there.night == nil && there.opened == nil && there.daytimeOn.isEmpty)
    #expect(there.chosen.apps.data == nil && there.seen.isEmpty)
    #expect(there.chosen.usual != nil && there.chosen.places.count == 2)
    #expect(there.counted == here.counted)
  }
}
