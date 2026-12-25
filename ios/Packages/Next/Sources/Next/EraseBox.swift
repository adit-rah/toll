import PostOffice
import Promises
import SavedFiles
import SavedFilesDevice

extension EraseOnPhone.Box {
  /// "Delete everything" closes the box friends' notes come to, now or whenever there's internet. It
  /// must be the one `Post` the app has: setting Friends up waits for it in there.
  init(_ post: Post) {
    self.init(
      delete: { await post.deleteBoxes()?.mapValues(BoxAnswer.init) },
      goOn: { await post.goOnClosing()?.mapValues(BoxAnswer.init) })
  }
}

extension BoxAnswer {
  init(_ answer: BoxClosing) {
    self =
      switch answer {
      case .closed: .closed
      case .elsewhere: .elsewhere
      case .waiting: .waiting
      case .noKeys: .noKeys
      }
  }
}
