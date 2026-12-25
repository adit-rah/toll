import BadNightPages
import Promises

/// The day after a night someone called bad.
public final class RoughDayKeeper: SavedKeeper<RoughDay>, MadePart {
  public init(_ context: PartContext) {
    super.init("bad-night", in: .roughDay, context) { $0.keepRoughDay($1) }
  }
}
