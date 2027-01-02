import Pages

/// How much of a page is seen before it's scrolled. Heights are in its column, from the top.
public struct InSight: Equatable, Sendable {
  /// How tall all that scrolls is, and its room. Until they're measured it's longer than that.
  public var height = Double.infinity
  public var room = 0.0
  /// Where the first row or control ends.
  public var firstEnds: Double?
  /// Where the page's buttons begin while they scroll with it. Nil while they stay put under it. Until
  /// that's measured there's no room for them.
  public var buttonsBegin: Double? = -.infinity

  public init() {}

  public var isLong: Bool { height > room + 1 }

  /// Whether the first row or control is whole over the buttons, also where they'd have to stay put first.
  var showsFirst: Bool {
    guard let firstEnds else { return false }
    let buttons = buttonsBegin.map { height - $0 }
    // Measured either way it's the same but for a part of a point, and they'd go back and forth on that.
    let nearly = buttons == nil ? 1.0 : 0
    return firstEnds + StageNumbers.fadeOverFoot + (buttons ?? 0) <= room + nearly
  }
}

extension Arrangement {
  /// Whether its buttons stay put under what scrolls, or come after the last of it.
  public func staysPut(_ sight: InSight) -> Bool {
    !sight.isLong || !choosing && (!showsFirst || sight.showsFirst)
  }

  /// What a page's land begins at, and is measured by: the first of its title and words under a view, and
  /// on Tonight the first of what hangs. `stays` is whether its buttons stay put, under the rest.
  public enum Land: Sendable { case top, hangs, foot }

  public func land(_ layout: Page.Layout, stays: Bool) -> Land {
    if layout == .view, !top.isEmpty { return .top }
    return stays && anchored.isEmpty ? .foot : .hangs
  }
}
