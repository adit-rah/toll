import PlanPages
import Promises

/// Which lines set by hand someone said to keep where they are.
public final class KeptTimesKeeper: SavedKeeper<[String]>, MadePart {
  public init(_ context: PartContext) {
    super.init("keptTimes", in: .keptTimes, context, addsToWhatIsHeld: true) {
      guard $0.keepTime($1) else { return false }
      $0[OwnKey<[String]>("keptTimes")] = newestOfEachLine($0[OwnKey("keptTimes")] ?? [])
      return true
    }
  }
}

/// A line has one time at once, so only the last answer about it is still asked for. A name begins
/// with its line's kind, and the list is oldest first.
private func newestOfEachLine(_ names: [String]) -> [String] {
  var seen: Set<Substring> = []
  let newest = names.reversed().filter { seen.insert($0.prefix { $0 != " " }).inserted }
  return newest.reversed()
}
