import Foundation
import Promises
import StandIns
import Testing

@testable import Evening

struct OutsideTests {
  private let night = Night(year: 2026, month: 12, day: 23)
  private let outside = FactKey<Bool>("outside.today")

  private func at(_ hour: Int, _ minute: Int = 0, days: Int = 0) -> Snapshot {
    var now = Snapshot.standIn(at: .init(hour, minute))
    now.now = night.adding(days, in: now.calendar).date(at: .init(hour, minute), in: now.calendar)!
    return now
  }

  @Test func sayingSoHoldsPastNoonAndNotTheNextMorning() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "outside-\(UUID())")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let evening = try #require(Evening(.evening, in: folder, reminders: Book()))
    func said(_ now: Snapshot) -> Bool? {
      var now = now
      evening.fill(&now)
      return now.facts.value(outside, at: now.now)
    }
    #expect(said(at(7, 20)) == nil)
    let kept = await evening.carryOut(.iWentOutside, at(7, 30))
    #expect(kept)
    #expect(said(at(7, 31)) == true)
    // Noon to noon is a night, and a late morning goes past it. (12:10 pm is the next night's.)
    #expect(said(at(12, 10, days: 1)) == true)
    #expect(said(at(7, 0, days: 1)) == nil)
  }
}
