import Foundation
import SavedFiles

/// The diary between one run and the next. A file that can't be read or written is let go: it's only
/// ever a help, and nobody waits for it.
extension Diary {
  /// Before the first save, and once. What's been noted meanwhile comes after it.
  public func readEarlier(in folders: Folders, _ disk: any Disk) {
    guard let url = Self.url(in: folders), !state.withLock({ $0.hasEarlier }) else { return }
    let text: String
    if case .data(let data) = disk.look(at: url) {
      text = String(decoding: data, as: UTF8.self)
    } else {
      text = ""
    }
    let earlier = text.split(separator: "\n").compactMap(Self.line)
    state.withLock { state in
      // Deleted meanwhile, or read by someone else.
      guard !state.hasEarlier else { return }
      state.hasEarlier = true
      state.lines = earlier.map { (0, $0) } + state.lines
      state.trim()
    }
  }

  /// As the app leaves the front.
  public func save(in folders: Folders, _ disk: any Disk) {
    readEarlier(in: folders, disk)
    guard let url = Self.url(in: folders) else { return }
    let text = lines().kept.map { "\($0.at.timeIntervalSince1970) \($0.words)" }
    let data = Data(text.joined(separator: "\n").utf8)
    try? disk.put(data, at: url, opens: Saved.diary.opens, inBackup: false)
  }

  private static func url(in folders: Folders) -> URL? {
    folders.folder(for: Saved.diary.place)?.appendingPathComponent(Saved.diary.file.id)
  }

  private static func line(_ text: Substring) -> Line? {
    let parts = text.split(separator: " ", maxSplits: 1)
    guard parts.count == 2, let seconds = Double(parts[0]) else { return nil }
    return Line(at: Date(timeIntervalSince1970: seconds), words: String(parts[1]))
  }
}
