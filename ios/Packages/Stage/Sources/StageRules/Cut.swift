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

  /// A control or a picture as drawn: what shows, without the empty room around it. A box that only
  /// holds things, and a dividing line, are not among them.
  public struct Span: Equatable, Sendable {
    public let top: Double
    public let height: Double

    public init(top: Double, height: Double) {
      (self.top, self.height) = (top, height)
    }

    /// How much has to show, and how much has to be cut away, for the cut to be seen.
    var needed: Double { min(height / 3, StageNumbers.mostNeeded) }
  }

  /// Whether the edge is seen to cut something: a line of words through its middle, or enough of a
  /// control or a picture.
  public static func shows(at edge: Double, words: [Words], things: [Span]) -> Bool {
    words.contains { run in
      run.middles.contains { abs($0 - edge) <= run.line * StageNumbers.throughALine }
    }
      || things.contains {
        $0.height > 0 && edge - $0.top >= $0.needed && $0.top + $0.height - edge >= $0.needed
      }
  }

  /// How far up from `edge` the cut goes, so that a page which goes on looks like it. At the
  /// standard sizes it only reaches a line just above. At large text it goes as far as it takes to
  /// cut something.
  public static func lift(
    edge: Double, words: [Words], things: [Span] = [], large: Bool = false
  ) -> Double {
    let middles = words.flatMap(\.middles).filter { $0 < edge }
    guard large else {
      if shows(at: edge, words: words, things: []) { return 0 }
      guard let nearest = middles.max(), edge - nearest <= StageNumbers.mostLift else { return 0 }
      return edge - nearest
    }
    if shows(at: edge, words: words, things: things) { return 0 }
    let into = things.compactMap { thing -> Double? in
      let cut = min(edge, thing.top + thing.height - thing.needed)
      return thing.height > 0 && cut >= thing.top + thing.needed ? cut : nil
    }
    guard let cut = (middles + into).max(), edge - cut <= StageNumbers.mostLiftAtLargeText
    else { return 0 }
    return edge - cut
  }
}
