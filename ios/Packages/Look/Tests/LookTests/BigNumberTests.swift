import Testing

@testable import Look

@Suite struct BigNumberTests {
  private func read(_ words: String) -> [String] {
    BigNumber.pieces(words).map { $0.isUnit ? "(\($0.text))" : $0.text }
  }

  @Test func whatANumberCountsIsSmaller() {
    #expect(read("11:10\u{a0}pm") == ["11:10", "(pm)"])
    #expect(read("7\u{a0}h 13\u{a0}min") == ["7", "(h)", "13", "(min)"])
    #expect(read("11:10\u{a0}pm to 7:00\u{a0}am") == ["11:10", "(pm)", "(to)", "7:00", "(am)"])
  }

  @Test(arguments: [
    "midnight", "Nothing locks", "On", "3 a week", "9 hours", "to", "am", "7 7", "",
  ])
  func wordsStayWhole(_ words: String) { #expect(read(words) == [words]) }

  @Test func aNumberBeginsWhereSmallWordsDo() {
    #expect(
      BigNumber.toTheLeft("11:10", tabular: true) > BigNumber.toTheLeft("11:10", tabular: false))
    #expect(BigNumber.toTheLeft("Unlocked", tabular: false) == 0)
  }
}

/// The big digits were 3 points too high and the titles 2 too low, each lifted by a rule of its own.
@Test func aLineIsLiftedTheMoreTheTighterItIs() {
  func lift(_ style: TypeStyle) -> Double {
    FontFile.lift(size: style.size, line: style.lineHeight)
  }
  #expect(abs(lift(.title) - 2.44) < 0.01)
  #expect(abs(lift(.hero) - 10.56) < 0.01)
  #expect(abs(lift(.lead) + 0.78) < 0.01)
}
