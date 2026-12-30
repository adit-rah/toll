import Foundation
import Promises
import Testing

@testable import Friends

/// A month beside a friend whose changed app looks every hour and writes down all that arrives.
/// An early sleeper and a night owl choose the same notes and the same changes, at their own hours.
/// Nothing that arrives, or when, may tell them apart.
struct MonthTests {
  private struct Habits {
    /// When the app gets opened.
    let opens: [Int]
    /// When something that can wait gets changed: between one 6 pm and the next noon.
    let changes: Int
  }

  private func month(_ habits: Habits) async throws -> [String] {
    let two = try await Pair()
    let ada = try two.sam.friend().id
    var seen: [String] = []
    for day in 11...40 {
      for hour in 0..<24 {
        two.clock.now = at(day, hour, 30)
        if habits.opens.contains(hour) { await two.ada.look() }
        let evening = hour < 12 ? day - 1 : day
        if hour == habits.changes, evening % 3 == 0 {
          await two.ada.tap(.setLook(evening % 2 == 0 ? sea : rooftops))
        }
        // The one note a day they both choose to send.
        if hour == 13 {
          await two.ada.tap(.send(.bigDay, to: try two.ada.friend().id))
        }
        await two.sam.look()
        let now = two.sam.now
        seen.append(
          "\(day) \(hour) \(String(describing: now.windows[ada]?.look)) \(now.notes) \(now.friends)"
        )
      }
    }
    return seen
  }

  @Test func theMonthOfAnEarlySleeperLooksLikeANightOwls() async throws {
    let early = try await month(Habits(opens: [6, 7, 13, 21], changes: 21))
    let owl = try await month(Habits(opens: [1, 3, 13, 23], changes: 2))
    // 9 pm and the 2 am after it are one evening, and the same noon gives both out.
    let differ = zip(early, owl).first { $0 != $1 }
    #expect(early.count == owl.count && differ == nil, "\(String(describing: differ))")
  }
}
