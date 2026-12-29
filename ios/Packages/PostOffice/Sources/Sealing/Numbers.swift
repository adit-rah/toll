/// Every number that can be adjusted. The server's own are in post-office/src/limits.ts.
public enum Numbers {
  /// A note is refused this many days after the day it was sealed. Days, not moments: the friend's
  /// phone learns nothing finer about when it was written. The server erases it at 48 hours.
  public static let daysToLive = 2
  /// What can wait is good for this long: a take down has to reach a phone that's been away.
  public static let daysHeld = 30
  /// How long a note that arrived is kept if the friends part never says it has it.
  public static let daysKeptUnread = 14
  /// Notes a later version wrote, kept to be read after an update: how many, how many from one
  /// sender, and how many bytes in all. The oldest go first.
  public static let mostKept = 60
  public static let mostKeptFromOne = 20
  public static let mostKeptBytes = 100_000
  /// Of those this version can't even open.
  public static let mostShut = 10
  /// The most batches taken from the server in one go.
  public static let mostBatches = 40
  /// The most notes one thing can be split into. Only a gift's receipt needs more than one.
  public static let mostParts = 12
  /// Ids of notes already taken. Kept by count, not age, so a clock turned back and forth forgets none.
  public static let mostSeen = 4000
  /// The most notes taken from one answer, and hashes sent back. The server's `notesAtOnce`.
  public static let notesAtOnce = 90
  /// Passes one box takes (`mostPasses` at the server), and how many of them may be links waiting for
  /// an answer, so there's always room for real friends.
  public static let mostPasses = 40
  public static let mostInvitations = 20
  /// Bytes remembered about one friend.
  public static let mostRemembered = 4096
  /// Days an invitation link is good for.
  public static let linkDays = 7
  /// Days past a link's end that an answer sent may still be heard.
  public static let linkRoom = 2
  /// Cancelled passes one call can name (`cancelledAtOnce` at the server).
  public static let cancelledAtOnce = 90
  /// Notes one pass may bring in any hour and any day, as the server counts (`notesAnHour`,
  /// `notesADay`). Over them it drops a note and says nothing.
  public static let notesAnHour = 12
  public static let notesADay = 20
  /// Nothing leaves this phone for a friend from the start of the first hour until the start of the
  /// second, by its own clock: a note arriving then would say its sender was awake.
  public static let quietFrom = 0
  public static let quietUntil = 5
  /// Pauses before trying the server again, in seconds.
  public static let retryAfter = [1, 4]
  /// How long one send may go on for, in seconds.
  public static let sendingSeconds = 60.0
  public static let requestTimeout = 10.0
}
