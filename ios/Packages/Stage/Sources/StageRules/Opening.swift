/// An opening is the launch screen and then the first page. While the plan is still being read, the
/// launch screen's ground stays, bare.
public enum Opening {
  /// Seconds of reading before anything is said on the ground.
  public static let wordsAfter = 1.5

  public static func showsWords(waited seconds: Double) -> Bool { seconds >= wordsAfter }
}
