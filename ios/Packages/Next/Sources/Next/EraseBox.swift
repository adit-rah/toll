import PostOffice
import Promises
import SavedFiles
import SavedFilesDevice

extension EraseOnPhone.Box {
  /// "Delete everything" closes the box friends' notes come to, now or whenever there's internet. It
  /// must be the one `Post` the app has: setting Friends up waits for it in there.
  init(_ post: Post) {
    self.init(
      close: { await BoxAnswer(closing: post, takingOver: $0) },
      finish: { await BoxAnswer(finishing: post) },
      isHere: {
        // Not known counts as here: then nothing is closed.
        do throws(PostError) { return try await post.friendsHere() == .here } catch { return true }
      })
  }
}

extension BoxAnswer {
  init(closing post: Post, takingOver: Bool) async {
    do throws(PostError) {
      try await post.closeBox(takingOver: takingOver)
      self = .closed
    } catch {
      self =
        switch error {
        case .movedAway: .elsewhere
        case .looking: .noKeys
        default: .waiting
        }
    }
  }

  init(finishing post: Post) async {
    self =
      switch await post.goOnClosingBox() {
      case .closed:
        // Stopped after the answer and before it was written down, it's still to be told.
        (try? await post.friendsHere()) == .elsewhere ? .elsewhere : .closed
      case .elsewhere: .elsewhere
      case .waiting: .waiting
      case .noKeys: .noKeys
      }
  }
}
