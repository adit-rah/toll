import Look
import Pages

/// Where everything on a page stands, from top to bottom. The gaps are measured from letter to letter,
/// and this is the one place they're put between the parts of a page.
public struct Column: Equatable, Sendable {
  /// One thing in it, as tall as it's drawn.
  public struct Piece: Equatable, Sendable {
    public let kind: BlockKind
    public let empty: Empty
    /// It hangs from the bottom, with everything after it.
    public let hangs: Bool
    public var height: Double

    public init(_ kind: BlockKind, _ empty: Empty, hangs: Bool, height: Double = 0) {
      (self.kind, self.empty, self.hangs, self.height) = (kind, empty, hangs, height)
    }
  }

  /// Where each begins.
  public private(set) var tops: [Double] = []
  /// How tall it all is. Never under the room there is.
  public private(set) var height = 0.0

  /// `begins` is where the first letter stands on a page that's read from the top, and `ends` is what's
  /// left under the last, from the letters to the bottom. Under a view it stands on the first of the
  /// `levels` that leaves room for all of it. What's spare goes before what hangs, and so between the words
  /// and what a thumb is for.
  /// `between` is the view that large words have between them and what hangs, from letter to letter. It
  /// takes only what the first screen can spare once the first thing on the land is whole.
  public init(
    _ pieces: [Piece], on layout: Page.Layout, begins: Double, ends: Double, room: Double,
    levels: [Standing] = [], between: Double = 0
  ) {
    let land = pieces.firstIndex(where: \.hangs)
    var next = 0.0
    var before: Piece?
    for (index, piece) in pieces.enumerated() {
      if let before {
        let gap = BlockKind.gap(before.kind, piece.kind, on: layout)
        let usual = gap.between(before.empty, piece.empty)
        let spare = min(
          between - before.empty.below - piece.empty.above,
          room - StageNumbers.fadeOverFoot - next - piece.height)
        next += index == land && spare >= Metrics.View.leastBetween ? spare : usual
      } else {
        next += begins - piece.empty.above
      }
      tops.append(next)
      next += piece.height
      before = piece
    }
    var needed = next + (before.map { ends - $0.empty.below } ?? 0)
    // From its first letter to the bottom it's as tall wherever it stands.
    let highest = room - (needed - begins)
    if let level = levels.first(where: { highest >= $0.highest }) {
      let lower = min(level.lowest, highest) - begins
      for index in tops.indices { tops[index] += lower }
      needed += lower
    }
    height = max(needed, room)
    guard let land, height > needed else { return }
    for index in land..<pieces.count { tops[index] += height - needed }
  }
}
