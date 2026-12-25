import Foundation
import Messages
import Promises
import SavedFiles
import SavedFilesDevice

/// What the lock, the app and the messages left in the shared folder. One that isn't there or can't be
/// read is the same as none. The widget writes nothing.
struct WidgetFiles {
  let answer: WidgetAnswer?
  let day: WidgetDay?
  let history: History

  static func read() -> WidgetFiles {
    let shared = Folders.onPhone(isApp: false)?.shared
    func found<Value: Decodable>(_ path: String) -> Value? {
      guard let file = shared?.appendingPathComponent(path),
        let data = try? Data(contentsOf: file)
      else { return nil }
      return try? JSONDecoder().decode(Value.self, from: data)
    }
    return WidgetFiles(
      answer: found(WidgetAnswer.file), day: found(WidgetDay.file),
      history: found("kept/\(History.file.id)") ?? History())
  }
}
