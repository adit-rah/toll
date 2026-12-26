import Foundation
import Promises
import Synchronization
import Testing

/// Each page's own tests open it directly. These come in the ways someone can.
@Suite struct WaysInTests {
  /// Pages that are opened and that no feature draws: the `later` lines in Features/.
  private static let notBuilt: Set<String> = {
    let folder = URL(filePath: #filePath).appending(path: "../../../Features").standardized
    let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path())) ?? []
    let lines = names.flatMap { name in
      let text = try? String(contentsOf: folder.appending(path: name), encoding: .utf8)
      return (text ?? "").split(separator: "\n")
    }
    return Set(lines.filter { $0.hasPrefix("later ") }.map { String($0.dropFirst(6)) })
  }()

  @Test func everyPageCanBeReached() {
    let entrances = House.entrances(at: Days.plain + Days.varied)
    let walk = House.walk(from: entrances, at: Days.walked)
    let lost = Set(House.drawn.subtracting(walk.reached).map(\.rawValue))
    let listed = Set(NoWayIn.pages.keys)
    #expect(lost.subtracting(listed).sorted() == [], "built, and nothing leads to them")
    #expect(listed.subtracting(lost).sorted() == [], "on the list, and reached or gone")
    let nowhere = walk.reached.subtracting(House.drawn).map(\.rawValue)
    #expect(
      Set(nowhere).subtracting(Self.notBuilt).sorted() == [], "opened, and nothing draws them")
  }

  @Test func everythingTurnedOnCanBeTurnedOff() {
    let rows = Ways.all
    let found = Mutex<[Int: Bool]>([:])
    DispatchQueue.concurrentPerform(iterations: rows.count) { index in
      let can = rows[index].canBeTurnedOff
      found.withLock { $0[index] = can }
    }
    for (index, row) in rows.enumerated() {
      if let why = row.stuck {
        #expect(found.withLock { $0[index] } == false, "\(row.name) can be turned off now: \(why)")
      } else {
        #expect(found.withLock { $0[index] } == true, "\(row.name): nothing turns it off")
      }
    }
  }

  /// A new situation gets a row in `Ways`, or ends by itself.
  @Test func everySituationHasARow() {
    var situation = Situation(rawValue: 1)
    while situation.rawValue <= Situation.ramadan.rawValue {
      #expect(Ways.listed.union(Ways.endsByItself).contains(situation), "\(situation.rawValue)")
      situation = Situation(rawValue: situation.rawValue << 1)
    }
  }
}
