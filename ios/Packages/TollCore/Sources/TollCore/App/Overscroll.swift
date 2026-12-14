import Foundation

/// Pulling Tonight or Your sleep down past the top (D154, the founder's request): the sky goes on
/// above its edge, and its space has depth. Two layers of stars come down into the gap as it opens,
/// the far one slowly and the near one faster, while the sky's edge comes down with the pull. With
/// Reduce Motion both come down with the edge, so the sky simply goes on above it, still. Nothing
/// here runs while nothing is pulled.
public enum Overscroll {
  /// A star of the space above the sky: across the field and down it (both 0 to 1, from the field's
  /// top to the sky's edge), its radius in points, its opacity, and which layer it's in.
  public struct Star: Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var radius: Double
    public var brightness: Double
    public var near: Bool
  }

  /// How far the content has been pulled down past its top, in points; 0 when it hasn't.
  public static func pull(offset: Double, topInset: Double) -> Double {
    max(0, -(offset + topInset))
  }

  /// How far down a layer has come for a pull: a share of it by the layer's depth, or all of it
  /// with Reduce Motion, so nothing moves against anything else.
  public static func shift(
    pull: Double, near: Bool, reduceMotion: Bool, config: TollConfig = .defaults
  ) -> Double {
    let pull = max(0, pull)
    guard !reduceMotion else { return pull }
    return pull * (near ? config.sky.overscrollNearDepth : config.sky.overscrollFarDepth)
  }

  /// The space's stars, fixed by a seed: many small faint far ones, fewer larger near ones.
  public static func field(config: TollConfig = .defaults) -> [Star] {
    var random = SplitMix(seed: 0x5BACE_0254)
    func stars(_ count: Int, near: Bool) -> [Star] {
      (0..<max(0, count)).map { _ in
        let x = random.unit()
        let y = random.unit()
        let size = random.unit()
        let light = random.unit()
        return Star(
          x: x, y: y, radius: near ? 0.7 + 0.7 * size : 0.4 + 0.4 * size,
          brightness: near ? 0.45 + 0.35 * light : 0.15 + 0.3 * light, near: near)
      }
    }
    return stars(config.sky.overscrollFarStars, near: false)
      + stars(config.sky.overscrollNearStars, near: true)
  }

  /// Where a star of the field is on screen, in points down from the top of the gap the pull has
  /// opened, given the field's height in points.
  public static func y(
    _ star: Star, pull: Double, reduceMotion: Bool, config: TollConfig = .defaults
  ) -> Double {
    let field = config.sky.overscrollField
    return (star.y - 1) * field
      + shift(pull: pull, near: star.near, reduceMotion: reduceMotion, config: config)
  }
}
