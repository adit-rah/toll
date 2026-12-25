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
          // Another iPhone has taken it over, so there's nothing to close from here.
          return error == .movedAway
        }
      },
      finish: { await post.finishClosingBox() },
      forget: { await post.forgetClosingBox() })
  }
}
