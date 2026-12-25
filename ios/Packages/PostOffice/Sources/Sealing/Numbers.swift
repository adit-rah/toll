/// Every number that can be adjusted. The server's own are in post-office/src/limits.ts.
public enum Numbers {
  /// A note is refused this many days after the day it was sealed. Days, not moments: the friend's
  /// phone learns nothing finer about when it was written. The server erases it at 48 hours.
  public static let daysToLive = 2
  /// How long a note that arrived is kept if the friends part never says it has it.
  public static let daysKeptUnread = 14
  /// The most batches taken from the server in one go.
  public static let mostBatches = 40
  /// The most notes one thing can be split into. Only a gift's receipt needs more than one.
  public static let mostParts = 12
  /// Nothing leaves this phone for a friend from the start of the first hour until the start of the
  /// second, by its own clock: a note arriving then would say its sender was awake.
  public static let quietFrom = 0
  public static let quietUntil = 5
  /// Pauses before trying the server again, in seconds.
  public static let retryAfter = [1, 4]
  public static let requestTimeout = 10.0
}
