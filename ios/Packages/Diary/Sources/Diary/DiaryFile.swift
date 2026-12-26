import Foundation
import SavedFiles
import Synchronization

/// The file the diary goes into, one line at a time as each step happens, so that it's there when the app
/// is stopped in the middle. Whoever adds a line goes on at once, and a line that can't be written is let
/// go: it's only ever a help.
final class DiaryFile: Sendable {
  /// In bytes. It's never larger, and is cut back to half of it. A step has about 60.
  static let most = 64 * 1024

  private struct Place: Sendable {
    let url: URL
    let disk: any Disk
    let found: @Sendable ([Line]) -> Void
  }
  private struct State {
    var waiting: [(line: Line, token: Int)] = []
    var isWriting = false
    var place: Place?
  }
  private let state = Mutex(State())
  /// Its size as far as is known. Nil until it's been read.
  private let size = Mutex<Int?>(nil)
  /// One after the other. Soon, because a crash doesn't wait.
  private let queue = DispatchQueue(label: "what-happened", qos: .userInitiated)

  func add(_ line: Line, _ token: Int) {
    let begins = state.withLock { state in
      state.waiting.append((line, token))
      // Nowhere to put them yet, or a disk that doesn't answer.
      if state.waiting.count > Diary.most { state.waiting.removeFirst() }
      return Self.begins(&state)
    }
    if begins { queue.async { [self] in write() } }
  }

  func begin(in folder: URL, _ disk: any Disk, _ found: @escaping @Sendable ([Line]) -> Void) {
    let begins = state.withLock { state in
      state.place = Place(url: Self.url(in: folder), disk: disk, found: found)
      return Self.begins(&state)
    }
    if begins { queue.async { [self] in write() } }
  }

  func forget() { state.withLock { $0.waiting = [] } }
  func wait() { queue.sync {} }

  static func read(in folder: URL, _ disk: any Disk) -> [Line] {
    guard case .data(let data) = disk.look(at: url(in: folder)) else { return [] }
    return Line.read(data)
  }

  private static func url(in folder: URL) -> URL {
    folder.appendingPathComponent("what-happened.txt")
  }

  private static func begins(_ state: inout State) -> Bool {
    guard state.place != nil, !state.isWriting else { return false }
    state.isWriting = true
    return true
  }

  // MARK: - On the queue

  private func write() {
    guard let place = state.withLock({ $0.place }), isRead(place) else {
      // It can't be opened yet. The next line tries again, and these wait for it.
      state.withLock { $0.isWriting = false }
      return
    }
    while let next = next() { write(next.line.written(next.token), place) }
  }

  private func next() -> (line: Line, token: Int)? {
    state.withLock { state in
      if state.waiting.isEmpty {
        state.isWriting = false
        return nil
      }
      return state.waiting.removeFirst()
    }
  }

  /// Before the first line, so that what earlier runs left is never written over unseen.
  private func isRead(_ place: Place) -> Bool {
    if size.withLock({ $0 }) != nil { return true }
    switch place.disk.look(at: place.url) {
    case .shut: return false
    case .nothing:
      size.withLock { $0 = 0 }
      place.found([])
    case .data(let data):
      place.found(Line.read(data))
      cutBack(place)
    }
    return true
  }

  private func write(_ data: Data, _ place: Place) {
    func fits() -> Bool { (size.withLock { $0 } ?? 0) + data.count <= Self.most }
    if !fits() { cutBack(place) }
    guard fits() else { return }
    try? place.disk.extend(place.url, by: data, opens: Saved.diary.opens)
    // Counted also when it failed: a part of it may be there.
    size.withLock { $0 = ($0 ?? 0) + data.count }
  }

  /// The newest half, in the place of the whole. Stopped anywhere in it, one of the two is there.
  private func cutBack(_ place: Place) {
    let found = place.disk.look(at: place.url)
    // iPhone cleared it away, or everything was deleted.
    if case .nothing = found { size.withLock { $0 = 0 } }
    guard case .data(let data) = found else { return }
    let half = data.suffix(Self.most / 2)
    guard data.count > Self.most / 2, let start = half.firstIndex(of: 0x0A) else {
      return size.withLock { $0 = data.count }
    }
    let new = place.url.appendingPathExtension("new")
    do {
      try place.disk.put(Data(half[start...]), at: new, opens: Saved.diary.opens, inBackup: false)
      try place.disk.move(new, over: place.url)
      size.withLock { $0 = half.endIndex - start }
    } catch {
      try? place.disk.remove(new)
      size.withLock { $0 = data.count }
    }
  }
}
