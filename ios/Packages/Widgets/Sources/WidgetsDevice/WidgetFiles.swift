import Foundation
import Messages
import Promises
import SavedFiles
import SavedFilesDevice
import WidgetRules

/// What the lock, the app and the messages left in the shared folder. One that isn't there or can't be
/// read is the same as none. The widget writes nothing.
struct WidgetFiles {
  let answer: WidgetAnswer?
  let day: WidgetDay?
  let history: History

  private static func found<Value: Decodable>(_ path: String) -> Value? {
    guard let file = Folders.onPhone(isApp: false)?.shared.appendingPathComponent(path),
      let data = try? Data(contentsOf: file)
    else { return nil }
    return LeftFile.value(Value.self, in: data)
  }

  static func friends() -> FriendsWidgetNote? { found(FriendsWidgetNote.file) }

  static func read() -> WidgetFiles {
    WidgetFiles(
      answer: found(WidgetAnswer.file), day: found(WidgetDay.file),
      history: found("kept/\(History.file.id)") ?? History())
  }
}
