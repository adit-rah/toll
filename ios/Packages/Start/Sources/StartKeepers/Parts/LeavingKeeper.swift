import Promises
import QuestionPages

/// When someone usually leaves home.
public final class LeavingKeeper: SavedKeeper<LeavingKept>, MadePart {
  public init(_ context: PartContext) {
    super.init("leaving", in: .leaving, context) { $0.keepLeaving($1) }
  }
}
