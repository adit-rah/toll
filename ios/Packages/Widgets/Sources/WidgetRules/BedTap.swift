import Foundation
import Promises

/// "Lock now" under a friend's "Go to bed". The note is put away only once apps are locked: without
/// Screen Time access or before setup the lock says no, and the note has to stay to be seen.
public enum BedTap {
  public static func perform(_ friend: UUID, send: Tapper.Send) async {
    let done = await send(.lock(.lockNow(from: .friend)))
    guard done.status?.isLocked == true else { return }
    _ = await send(.friends(.doneWithGoToBed(friend)))
  }
}
