/// Where what scrolls is cut off. A page whose edge falls between two lines looks finished, so the
/// edge is raised until it goes through words.
public enum Cut {
  /// Words as drawn, down from the top of what scrolls. Every line takes exactly `line`.
  public struct Words: Equatable, Sendable {
    public let top: Double
    public let height: Double
    public let line: Double

    public init(top: Double, height: Double, line: Double) {
      (self.top, self.height, self.line) = (top, height, line)
    }

    var middles: [Double] {
      guard line > 0 else { return [] }
      let lines = max(1, Int((height / line).rounded()))
      return (0..<lines).map { top + (Double($0) + 0.5) * line }
    }
  }

  /// Anything drawn that isn't a line of words: a block, a picture, a button.
  public struct Span: Equatable, Sendable {
    public let top: Double
    public let height: Double

    public init(top: Double, height: Double) {
      (self.top, self.height) = (top, height)
    }
  }

  /// How far up from `edge` the cut goes. Nothing when it's already through a line. A short way
  /// reaches the line just above. Further only when the edge cuts nothing at all: a page that goes
  /// on and ends in a gap looks finished.
  public static func lift(edge: Double, words: [Words], things: [Span] = []) -> Double {
    let through = words.contains { run in
      run.middles.contains { abs($0 - edge) <= run.line * StageNumbers.throughALine }
    }
    if through { return 0 }
    let nearest = words.flatMap(\.middles).filter({ $0 < edge }).max()
    if let nearest, edge - nearest <= StageNumbers.mostLift { return edge - nearest }
    let drawn = things + words.map { Span(top: $0.top, height: $0.height) }
    if drawn.contains(where: { $0.top < edge && edge < $0.top + $0.height }) { return 0 }
    guard let lowest = drawn.map({ $0.top + $0.height }).filter({ $0 <= edge }).max()
    else { return 0 }
    // Into the last line, or into the picture or button that stands under it.
    let wordsLowest = words.contains { $0.top + $0.height >= lowest - 1 && $0.top < lowest }
    let cut = wordsLowest ? nearest ?? lowest : lowest - StageNumbers.cutInto
    return edge - cut <= StageNumbers.mostLiftFromAGap ? edge - cut : 0
  }
}
