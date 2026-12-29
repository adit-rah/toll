import Testing

@testable import StageRules

/// The numbers over upright bars may be wider than their bars, and never touch.
@Suite struct BarValuesTests {
  private let width = 342.0

  private func placed(_ widths: [Double?]) -> [Double?] {
    BarValues.centers(widths, across: width, gap: 6)
  }

  @Test func oneStandsOverItsBarAndWiderThanIt() {
    let found = placed([nil, nil, 90, nil, nil, nil, nil])
    #expect(found[2] == 2 * (width + 6) / 7 + ((width + 6) / 7 - 6) / 2)
    #expect(found.compactMap { $0 }.count == 1)
  }

  @Test func theSecondOfTwoNeighborsGoesWithout() {
    let found = placed([nil, nil, 70, 70, nil, nil, nil])
    #expect(found[2] != nil && found[3] == nil)
  }

  @Test func twoFartherApartBothShowUnlessTheyWouldTouch() {
    #expect(placed([nil, nil, 90, nil, nil, nil, 90]).compactMap { $0 }.count == 2)
    #expect(placed([nil, nil, 120, nil, 120, nil, nil]).compactMap { $0 }.count == 1)
  }

  @Test func noneRunsOffTheEdge() {
    let found = placed([140, nil, nil, nil, nil, nil, 140])
    #expect(found[0] == 70 && found[6] == width - 70)
  }
}
