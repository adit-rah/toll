import PlanPages
import Promises

/// Which lines set by hand someone said to keep where they are.
public final class KeptTimesKeeper: SavedKeeper<[String]>, MadePart {
  public init(_ context: PartContext) {
    super.init("keptTimes", in: .keptTimes, context, addsToWhatIsHeld: true) { $0.keepTime($1) }
  }
}
