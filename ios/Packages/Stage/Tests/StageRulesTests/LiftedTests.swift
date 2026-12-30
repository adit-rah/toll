import Testing

@testable import StageRules

@Suite struct LiftedTests {
  private func lifted(from: Int, to: Int) -> Lifted {
    var row = Lifted("row", at: from)
    row.to = to
    return row
  }

  /// What was at 1 is held over 3: the two it passed go up, and the rest stay.
  @Test func theOthersMakeRoomByOnePlaceAndNoMore() {
    #expect((0..<5).map { lifted(from: 1, to: 3).away($0, place: 1) } == [0, 0, -1, -1, 0])
    #expect((0..<5).map { lifted(from: 3, to: 1).away($0, place: 3) } == [0, 1, 1, 0, 0])
    #expect((0..<5).allSatisfy { lifted(from: 2, to: 2).away($0, place: 2) == 0 })
  }

  @Test(arguments: [(0, 3), (3, 0), (1, 2), (2, 2), (4, 1)])
  func nobodyIsSeenToMoveWhenTheOrderChanges(from: Int, to: Int) {
    let row = lifted(from: from, to: to)
    let names = ["a", "b", "c", "d", "e"]
    var after = names
    after.insert(after.remove(at: from), at: to)
    for name in names {
      guard let old = names.firstIndex(of: name), let new = after.firstIndex(of: name) else {
        continue
      }
      #expect(old + row.away(old, place: from) == new + row.away(new, place: to), "\(name)")
    }
  }
}
