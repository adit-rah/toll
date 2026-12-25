import Foundation
import Promises
import Testing

@testable import LockRules

/// Every file the lock before this one ever wrote, read by this one.
struct OldLockTests {
  static let files = [
    "v1", "v2-01-blocks", "v2-10-last-night", "v3", "v4", "v5", "v6", "v7", "v8", "v9", "v10",
    "v11",
    "v12", "v13", "v14", "v15",
  ]
  static let calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }()

  static func read(_ name: String) throws -> OldLock {
    let url = try #require(
      Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "OldFiles"))
    return try #require(OldLock(try Data(contentsOf: url)))
  }

  static func date(_ text: String) throws -> Date { try Date(text, strategy: .iso8601) }

  /// 11:05 pm on the night each of these files was saved in.
  @Test(arguments: files)
  func theLockThatsOnComesAcross(name: String) throws {
    let now = try Self.date("2026-11-17T23:05:00Z")
    let book = LockBook(try Self.read(name), at: now, in: Self.calendar)
    #expect(book.night?.span.unlock == (try Self.date("2026-11-18T07:00:00Z")))
    #expect(book.apps.data == Data([1]) && book.apps.isChosen && book.setUpAt != nil)
    #expect(book.usual?.byWeekday.count == 7)
    #expect(book.home?.latitude == 51.5 && book.rules.onlyAtHome)
    if name != "v1" {
      #expect(book.daytime.map(\.name) == ["Study"] && book.daytime.first?.weekdays == Set(2...6))
      #expect(book.daytime.first?.from == .init(9) && book.daytime.first?.to == .init(17))
      #expect(book.daytime.first?.place == book.places.last?.id)
      #expect(book.daytimeApps.first?.apps.data == Data([2]))
    }
  }

  @Test func theNewestFileInFull() throws {
    let now = try Self.date("2026-11-17T23:05:00Z")
    let book = LockBook(try Self.read("v15"), at: now, in: Self.calendar)
    #expect(book.usual?.byWeekday[3] == .init(lock: .init(22, 15), unlock: .init(7, 10)))
    #expect(book.rules.unlocksAWeek == 4 && book.unlocksLeft(at: now, in: Self.calendar) == 3)
    #expect(book.unlock?.isOpen == true)
    #expect(book.unlock?.locksAgain == (try Self.date("2026-11-17T23:11:00Z")))
    #expect(book.daytimeApps.first?.apps.keptOpen == Data([5]))
    #expect(book.later.count == 2 + 1, "new times, 3 a week, and Study deleted")
    #expect(book.places.last?.meters == 200)
    #expect(book.access == .allowed)
  }

  /// The old file is never written, so the same file has to give the same lock at every look.
  @Test func theSameEveryTime() throws {
    let now = try Self.date("2026-11-17T23:05:00Z")
    let books = try (0..<2).map { _ in
      LockBook(try Self.read("v15"), at: now, in: Self.calendar)
    }
    #expect(books[0] == books[1])
  }

  /// Asleep from 12:30 am: Friday's lock starts on Saturday by the calendar, and early versions saved
  /// the evening.
  @Test(arguments: [(12, [5, 6]), (15, [6, 7])])
  func aNightThatStartsAfterMidnight(version: Int, days: [Int]) throws {
    var old = OldPhone(bed: .init(0, 30), wake: .init(8))
    old.change = { file in
      file["schema"] = version
      guard var blocks = file["blocks"] as? [[String: Any]] else { return }
      blocks[0]["schedule"] = [
        "rules": [["days": days, "window": ["start": "00:30", "end": "08:00"]]]
      ]
      file["blocks"] = blocks
    }
    let file = try old.file(until: nil, setUp: try Self.date("2026-12-01T12:00:00Z"))
    let lock = try #require(OldLock(file))
    // Friday and Saturday evenings.
    #expect(
      LockBook(lock, at: try Self.date("2026-12-07T12:00:00Z"), in: Self.calendar).usual?.byWeekday
        == [
          6: .init(lock: .init(0), unlock: .init(8, 10)),
          7: .init(lock: .init(0), unlock: .init(8, 10)),
        ])
  }

  @Test func whatCantBeReadIsLeftOut() throws {
    var old = OldPhone(days: 2)
    old.change = { file in
      guard var blocks = file["blocks"] as? [[String: Any]] else { return }
      blocks[1]["schedule"] = "later"
      file["blocks"] = blocks
      file["door"] = 7
      file["supplies"] = ["sleep": "none"]
      file["runtime"] = nil
    }
    let setUp = try Self.date("2026-12-01T12:00:00Z")
    let lock = try #require(OldLock(try old.file(until: nil, setUp: setUp)))
    let book = LockBook(lock, at: setUp, in: Self.calendar)
    #expect(book.usual != nil && book.daytime.count == 1)
    #expect(OldLock(Data("{".utf8)) == nil && OldLock(Data("{}".utf8)) == nil)
  }

  /// Monday to Friday from 9 am, and every night from 10:30 pm.
  @Test func theHoursThatOpenBeforeTheRest() throws {
    let night = #"{"start":"22:30","end":"07:00"}"#
    let day = #"{"start":"09:00","end":"17:00"}"#
    func file(_ hold: String = "") -> Data {
      Data(
        """
        {"windows":[\(night),\(day)],"rules":[{"days":[1,2,3,4,5,6,7],"window":\(night)},
        {"days":[1,2,3,4,5],"window":\(day)}]\(hold)}
        """.utf8)
    }
    func until(_ text: String, _ data: Data) throws -> Date? {
      OldHours.spare(data, at: try Self.date(text), in: Self.calendar)?.until
    }
    #expect(try until("2026-12-08T01:00:00Z", file()) == Self.date("2026-12-08T07:00:00Z"))
    #expect(try until("2026-12-08T07:00:00Z", file()) == .distantPast)
    #expect(try until("2026-12-07T09:00:00Z", file()) == Self.date("2026-12-07T17:00:00Z"))
    #expect(try until("2026-12-06T09:00:00Z", file()) == .distantPast)
    let end = try Self.date("2026-12-06T12:00:00Z")
    let hold = #","hold":\#(end.timeIntervalSinceReferenceDate)"#
    #expect(try until("2026-12-06T09:00:00Z", file(hold)) == end)
    #expect(try until("2026-12-06T13:00:00Z", file(hold)) == .distantPast)
    #expect(try until("2026-12-06T09:00:00Z", Data("{}".utf8)) == nil)
  }

  /// There's room for 3 kinds of daytime hours. The others are there, turned off.
  @Test func tooManyDaytimeHours() throws {
    let setUp = try Self.date("2026-12-01T12:00:00Z")
    let lock = try #require(OldLock(try OldPhone(days: 7).file(until: nil, setUp: setUp)))
    let book = LockBook(lock, at: setUp, in: Self.calendar)
    #expect(book.daytime.count == 7 && book.daytime.filter(\.on).count == 3)
  }
}
