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

  private func read(_ disk: PretendDisk, copies: [String] = []) -> EarlierFolder.Found {
    EarlierFolder(shared: DeleteTests.shared, disk: disk).read(copies: copies, in: Self.calendar)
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

  /// It's still the same person. Their nights come over, and the rest is asked.
  @Test func aLostFileIsStillTheSamePerson() {
    let disk = PretendDisk()
    disk.put("{\"schema\":15,", at: Self.state)
    #expect(read(disk) == .lost(wasEnded: false))
    disk.put("", at: "/shared/old-lock-ended")
    #expect(read(disk) == .lost(wasEnded: true))
    for name in ["nights.jsonl", "windows.json", "state.unreadable-1700000000.json"] {
      let disk = PretendDisk()
      disk.put(Self.night, at: "/shared/\(name)")
      #expect(read(disk) == .lost(wasEnded: false), "\(name)")
    }
    let copy = "dusk-nights 1 2026\n1110 1 630 1140 640 0 0 - -\n"
    #expect(read(PretendDisk(), copies: [copy]) == .lost(wasEnded: false))
  }

  @Test func aFolderThatCantBeListedSaysNotYet() {
    let disk = PretendDisk()
    disk.put("{}", at: "/shared/windows.json")
    disk.hideNames()
    #expect(read(disk) == .shut)
  }

  @Test func whatTheNewAppWritesIsntTheEarlierOnes() {
    let disk = PretendDisk()
    for saved in Saved.all where saved.age != .earlier && saved.place == .shared {
      disk.put("{}", at: "/shared/\(saved.file.id)")
    }
    #expect(read(disk, copies: ["junk"]) == .nothing)
  }

  /// The first launch takes everything the earlier app wrote out of backups, and leaves it as it was.
  @Test func theFirstLaunchTakesTheEarlierFilesOutOfBackups() {
    let disk = PretendDisk()
    for path in [
      Self.state, "/shared/nights.jsonl", "/shared/model.json", "/shared/state.v14.json",
      "/own/Library/Application Support/setup-draft.json", "/shared/kept/plan.json",
      "/shared/settings.json",
    ] { disk.put("x", at: path) }
    let before = disk.files.mapValues(\.data)
    #expect(DeleteTests.folders.prepare(disk: disk))
    #expect(disk.inBackup == ["/shared/settings.json"])
    #expect(disk.files.mapValues(\.data) == before)
  }

  @Test func aLockedPhoneSaysNotYet() {
    let disk = PretendDisk()
    disk.put("{}", at: Self.state)
    disk.put(Self.night, at: "/shared/nights.jsonl")
    disk.lock(true)
    let folder = EarlierFolder(shared: DeleteTests.shared, disk: disk)
    #expect(folder.read(copies: [], in: Self.calendar) == .shut)
    #expect(folder.nights(copies: [], in: Self.calendar) == nil)
    disk.lock(false)
    #expect(folder.nights(copies: ["junk"], in: Self.calendar)?.count == 1)
  }
}
