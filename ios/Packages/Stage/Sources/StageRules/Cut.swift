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

  /// How far up from `edge` the cut goes. Nothing when it's already through a line, or when the
  /// nearest words are so far up that the room given away would be worse.
  public static func lift(edge: Double, words: [Words]) -> Double {
    let through = words.contains { run in
      run.middles.contains { abs($0 - edge) <= run.line * StageNumbers.throughALine }
    }
    if through { return 0 }
    guard let nearest = words.flatMap(\.middles).filter({ $0 < edge }).max(),
      edge - nearest <= StageNumbers.mostLift
    else { return 0 }
    return edge - nearest
  }
}
