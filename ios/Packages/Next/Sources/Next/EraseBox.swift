import PostOffice
import Promises
import SavedFilesDevice

extension EraseOnPhone.Box {
  /// "Delete everything" closes the box friends' notes come to, now or whenever there's internet.
  init(_ post: Post) {
    self.init(
      close: {
        do throws(PostError) {
          try await post.closeBox()
          return true
        } catch {
          // Another iPhone holds it, so nothing is left to close from here.
          return error == .movedAway
        }
      },
      finish: { await post.finishClosingBox() },
      isUsed: {
        // Not known counts as used: its key can't be made again.
        do throws(PostError) { return try await post.friendsHere() == .here } catch { return true }
      })
  }
}
