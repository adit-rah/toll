/// Every number that can be adjusted. The server's own are in post-office/src/limits.ts.
public enum Numbers {
  /// A note is refused this many days after the day it was sealed. Days, not moments: the friend's
  /// phone learns nothing finer about when it was written. The server erases it at 48 hours.
  public static let daysToLive = 2
  /// The most notes one thing can be split into. Only a gift's receipt needs more than one.
  public static let mostParts = 12
  /// Nothing leaves this phone from the start of this hour of its own day to the start of the next
  /// one, so no note's arrival says its sender was up in the night.
  public static let quietFrom = 0
  public static let quietUntil = 7
  /// Pauses before trying the server again, in seconds.
  public static let retryAfter = [1, 4]
  public static let requestTimeout = 10.0
}
