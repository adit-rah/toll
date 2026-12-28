import Foundation
import Promises
import Testing

@testable import SavedFiles

/// A file of which some can be read.
struct PartTests {
  private static let kept = URL(filePath: "/shared/kept")
  private static let path = "/shared/kept/all-nights.json"
  private static let aside = "/shared/kept/all-nights.aside-1.json"
  private static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }()
  private static let first = Night(year: 2025, month: 12, day: 1)
  private static let now = Date(timeIntervalSince1970: 1_798_200_000)

  private static func record(_ number: Int) -> NightRecord {
    let night = first.adding(number, in: calendar)
    return NightRecord(
      night: night, planned: night.span(lock: TimeOfDay(23), unlock: TimeOfDay(7), in: calendar),
      start: .onTime, end: .onTime, version: 7)
  }
  /// A year as the app writes it, with some nights changed.
  private static func year(_ change: [Int: (inout [String: Any]) -> Void]) throws -> String {
    var all = AllNights()
    all.add((0..<365).map(record), at: now, in: calendar)
    let json = try JSONSerialization.jsonObject(with: Format<AllNights>().encode(all))
    var file = try #require(json as? [String: Any])
    var value = try #require(file["value"] as? [String: Any])
    var records = try #require(value["records"] as? [[String: Any]])
    for (number, change) in change { change(&records[number]) }
    value["records"] = records
    file["value"] = value
    return String(decoding: try JSONSerialization.data(withJSONObject: file), as: UTF8.self)
  }
  private static func disk(_ change: [Int: (inout [String: Any]) -> Void]) throws -> PretendDisk {
    let disk = PretendDisk()
    disk.put(try year(change), at: path)
    return disk
  }
  private static func nights(_ disk: PretendDisk) throws -> [Int] {
    let file = try #require(NightsFile(kept: kept, disk: disk))
    let all = try #require(file.read())
    return all.records.compactMap { found in (0..<365).first { record($0) == found } }
  }

  @Test func oneOddNightCostsOneNight() throws {
    let disk = try Self.disk([
      7: { $0["start"] = ["laterThanEver": [String: Any]()] }, 9: { $0["night"] = "Monday" },
      200: { $0["unlocks"] = NSNull() },
      // What it can do without is left out, and the night stays.
      300: { $0["whyNotDue"] = "aNewReason" },
    ])
    #expect(try Self.nights(disk) == (0..<365).filter { ![7, 9, 200].contains($0) })
  }

  /// What someone wants forgotten may be in a copy.
  @Test func copiesCanGoByThemselves() throws {
    let disk = try Self.disk([7: { $0["night"] = "Monday" }])
    let store = try #require(
      SavedStore(.nights, in: Self.kept, format: Format(new: AllNights()), disk: disk))
    #expect(store.change { _ in } == .saved)
    #expect(disk.files[Self.aside] != nil)
    store.deleteCopies()
    #expect(disk.files[Self.aside] == nil && disk.files[Self.path] != nil)
  }

  @Test func aNightThatCantBeTrueCostsOneNight() throws {
    let disk = try Self.disk([
      1: { $0["night"] = ["year": 2090, "month": 1, "day": 1] },
      2: { $0["planned"] = ["lock": 800_000_000, "unlock": 800_000_000 + 40 * 3600] },
      3: { $0["planned"] = ["lock": 800_000_000, "unlock": 700_000_000] },
      4: { $0["unlockedAt"] = [1e300] }, 5: { $0["urgent"] = -1 },
      6: { $0["night"] = ["year": 2026, "month": 13, "day": 1] },
    ])
    #expect(try Self.nights(disk) == [0] + (7..<365))
  }

  /// The lock once wrote one less than none for a night that had none. That night is real, and stays.
  @Test func lessThanNoUnlocksIsNone() throws {
    let disk = try Self.disk([5: { $0["unlocks"] = -1 }])
    #expect(try Self.nights(disk) == Array(0..<365))
  }

  /// The phone's clock was set back. The nights are real, and stay.
  @Test func aNightAheadOfTheClockStays() throws {
    let disk = try Self.disk([:])
    let file = try #require(NightsFile(kept: Self.kept, disk: disk))
    let back = Self.now.addingTimeInterval(-200 * 86400)
    file.fill(from: [], earlier: { [] }, at: back, in: Self.calendar)
    #expect(try Self.nights(disk).count == 365)
  }

  /// Whatever step it dies at, nothing that was in the file is gone from the phone.
  @Test func theFileIsKeptAsItWasBeforeAnythingIsWritten() throws {
    let text = try Self.year([7: { $0["unlocks"] = "many" }])
    for step in 1...12 {
      for trouble in [PretendDisk.Trouble.stopsAt(step), .failsAt(step), .full] {
        let disk = PretendDisk()
        disk.put(text, at: Self.path)
        let file = try #require(NightsFile(kept: Self.kept, disk: disk))
        disk.set(trouble)
        file.fill(from: [Self.record(365)], earlier: { [] }, at: Self.now, in: Self.calendar)
        #expect(disk.files.values.contains { $0.data == Data(text.utf8) })
        disk.set(.none)
        #expect(
          file.fill(from: [Self.record(365)], earlier: { [] }, at: Self.now, in: Self.calendar))
        // A mark that couldn't be taken away says nothing about a whole file, and goes with the leftovers.
        let kept = disk.files.keys.filter { !$0.hasSuffix(Aside.trying("")) }
        #expect(kept.sorted() == [Self.aside, Self.path])
        #expect(disk.files[Self.aside]?.data == Data(text.utf8))
        #expect(disk.files[Self.path]?.data != Data(text.utf8))
      }
    }
  }

  @Test func whoeverReadsLearnsWhatsGone() throws {
    let disk = PretendDisk()
    let store = try StoreTests.store(disk, .plan)
    disk.put(#"{"schema":1,"value":{"count":2,"words":["a",3]}}"#, at: "/shared/kept/plan.json")
    guard case .part(let value, let lost) = store.read() else {
      Issue.record("nobody was told")
      return
    }
    #expect(value == Sample(words: ["a"], count: 2) && lost == ["words"])
  }

  /// "Not asked" and "no" would both be wrong.
  @Test func aBrokenAnswerIsNeverReadAsNone() throws {
    struct Asked: Codable, Sendable, Equatable {
      var health: Bool?
      var keepsUp: [String] = []
    }
    let disk = PretendDisk()
    let file = try #require(AnswersFile<Asked>(.health, kept: Self.kept, disk: disk))
    for broken in [#""health":"maybe","keepsUp":[]"#, #""keepsUp":["a",1]"#] {
      disk.put(#"{"schema":1,"value":{\#(broken)}}"#, at: "/shared/kept/health.json")
      #expect(file.read() == .unread)
    }
    // Answered again, it's saved, and the old file is beside it.
    #expect(file.keep(Asked(health: true)) && file.read() == .kept(Asked(health: true)))
    #expect(disk.files.count == 2)
  }

  /// An older file is kept too: a step can be wrong, and nobody would know until later.
  @Test func anOlderFileIsKeptWhenItsFirstReplaced() throws {
    let disk = PretendDisk()
    let format = Format<Sample>(
      schema: 2,
      steps: [
        1: { old in old.merging(["count": 5]) { first, _ in first } }
      ])
    let store = try StoreTests.store(disk, .plan, format)
    let old = #"{"schema":1,"value":{"words":["a"]}}"#
    disk.put(old, at: "/shared/kept/plan.json")
    #expect(store.change { $0?.count += 1 } == .saved)
    #expect(store.read().value == Sample(words: ["a"], count: 6))
    #expect(disk.files["/shared/kept/plan.aside-1.json"]?.data == Data(old.utf8))
    // Only the first time.
    #expect(store.change { $0?.count += 1 } == .saved && disk.files.count == 2)
  }

  /// A step that makes something that isn't JSON must not stop the app.
  @Test func aStepGoneWrongIsAFileThatCantBeRead() throws {
    let disk = PretendDisk()
    let format = Format<Sample>(schema: 2, steps: [1: { _ in ["count": Date()] }])
    let store = try StoreTests.store(disk, .plan, format)
    disk.put(#"{"schema":1,"value":{"words":["a"]}}"#, at: "/shared/kept/plan.json")
    guard case .unreadable = store.read() else {
      Issue.record("it was read")
      return
    }
  }
}
