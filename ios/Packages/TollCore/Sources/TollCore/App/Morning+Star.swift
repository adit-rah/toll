import Foundation

extension Morning {
  /// The star last night lit, on the first morning and on landmark mornings (D79, D155): where it
  /// would otherwise wait on Your sleep to be found. Nil while it isn't new or on other mornings.
  static func newStar(_ sky: Sky) -> Int? {
    guard sky.drawing.newest != nil, sky.nights == 1 || sky.landmark != nil else { return nil }
    return sky.nights
  }

  /// Whether the row's star arrives (one 450 ms appearance) rather than simply being there: only
  /// the first time the star is shown anywhere. `seen` is the count the sky last showed, which
  /// Your sleep keeps too, so the star arrives once in all, on Tonight or on Your sleep.
  public func newStarArrives(seen: Int) -> Bool {
    newStar.map { seen < $0 } ?? false
  }
}
