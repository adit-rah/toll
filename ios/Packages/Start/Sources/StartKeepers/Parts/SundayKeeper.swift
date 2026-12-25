import Promises
import SundayPages

/// That "just the lock" had its answer, and the Sunday the plan was kept.
public final class SundayKeeper: SavedKeeper<SundayKept>, MadePart {
  public init(_ context: PartContext) {
    super.init("sunday", in: .sunday, context) { $0.keepSunday($1) }
  }
}
