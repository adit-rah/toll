import Foundation

/// Settings › What stays open at night (D140): what Screen Time never locks, what the person
/// didn't choose, and the apps each block keeps open inside its categories. The apps themselves
/// are tokens only the Screen Time glue can draw, so this carries each block's encoding and count.
public struct StaysOpen: Equatable, Sendable {
  /// One block's kept-open apps, under its name.
  public struct Kept: Equatable, Sendable, Identifiable {
    public var id: BlockID
    public var name: String
    public var count: Int
    /// The encoded selection; only the Screen Time glue opens it.
    public var apps: Data
  }

  public var kept: [Kept]

  /// The blocks in force (an edit held until its block ends isn't, B-3), the night first, as on
  /// Blocks.
  public init(state: DuskState) {
    kept = state.blocks.sorted { $0.isSleep && !$1.isSleep }.compactMap { block in
      guard let apps = block.keepsOpen else { return nil }
      return Kept(
        id: block.id, name: block.isSleep ? Copy.Blocks.nightTitle : block.name,
        count: block.keptOpenCount, apps: apps)
    }
  }

  public var keptCount: Int { kept.map(\.count).reduce(0, +) }

  /// The row's line in Settings.
  public var detail: String { Copy.Settings.staysOpenDetail(kept: keptCount) }

  /// The sheet's words: what always works, then what the person chose to keep open, or how to.
  public var lines: [String] {
    [Copy.Settings.staysOpenAlways, Copy.Settings.staysOpenUnchosen]
      + (kept.isEmpty ? [Copy.Settings.staysOpenHow] : [])
  }
}
