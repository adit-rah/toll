import Foundation
import Opening

/// The note, in the app's own folder. It asks no other program for a turn and never waits for one.
struct NoteFile: NoteKeeping {
  let url: URL

  func read() -> Data? { try? Data(contentsOf: url) }

  func write(_ note: Data) {
    // Over the one before, in its place, so a full disk has room for it.
    if let file = try? FileHandle(forUpdating: url) {
      try? file.write(contentsOf: note)
      try? file.close()
      return
    }
    try? FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    #if os(iOS)
      try? note.write(to: url, options: .noFileProtection)
    #else
      try? note.write(to: url)
    #endif
    #if canImport(Darwin)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      var file = url
      try? file.setResourceValues(values)
    #endif
  }
}
