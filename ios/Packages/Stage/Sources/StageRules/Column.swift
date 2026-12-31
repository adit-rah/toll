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

  /// `begins` is where the first letter stands, from the top, and `ends` is what's left under the last,
  /// from the letters to the bottom. `view` is the least room for the view over a page whose words all
  /// hang: with less than that there's none, and they begin at the top as on a page for reading.
  public init(
    _ pieces: [Piece], on layout: Page.Layout, begins: Double, ends: Double, room: Double,
    view: Double = 0
  ) {
    var next = 0.0
    var before: Piece?
    for piece in pieces {
      next +=
        before.map {
          BlockKind.gap($0.kind, piece.kind, on: layout).between($0.empty.below, piece.empty.above)
        } ?? begins - piece.empty.above
      tops.append(next)
      next += piece.height
      before = piece
    }
    let needed = next + (before.map { ends - $0.empty.below } ?? 0)
    height = max(needed, room)
    let spare = height - needed
    guard spare > 0, let first = pieces.firstIndex(where: \.hangs) else { return }
    if first == 0, begins + spare < view { return }
    for index in first..<pieces.count { tops[index] += spare }
  }
}
