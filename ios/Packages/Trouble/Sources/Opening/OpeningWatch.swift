import Foundation
import Synchronization

/// Where the note is. Neither may throw, and what goes wrong is no note.
public protocol NoteKeeping: Sendable {
  func read() -> Data?
  func write(_ note: Data)
}

/// Whether the app gets as far as its first page. It notes that someone is opening it, and that the
/// page came and stayed. When two openings in a row never got there, the next is a bare one, which
/// starts nothing.
///
/// Only an opening someone asked for counts. An app that hangs can't say that it was left, so a freeze
/// that's swiped away counts, and leaving an app that works doesn't.
public final class OpeningWatch: Sendable {
  /// Openings in a row that never got there before one is bare.
  static let enough = 2
  /// How long the first page has to stay with its thread free, in seconds.
  public static let stays: TimeInterval = 5

  private enum Stage {
    /// Begun by iPhone, or not yet by anyone.
    case unseen
    case opening
    case left
    case there
    case bare
  }

  private let note: any NoteKeeping
  private let build: String
  /// The version that someone had last opened before this run. Nil when nobody had, or it can't be read.
  public let before: String?
  /// Openings in a row that never got there, up to this one.
  public let failed: Int
  /// When the last of those began.
  public let lastFailed: Date?
  private let stage: Mutex<Stage>

  /// Reads the note, and writes nothing.
  public init(_ note: some NoteKeeping, build: String) {
    let build = OpeningNote.name(build)
    let last = note.read().flatMap(OpeningNote.init)
    let found = last.flatMap { $0.build == build ? $0 : nil }
    let failed = found.map { $0.failed + ($0.isOpening ? 1 : 0) } ?? 0
    self.note = note
    self.build = build
    before = last?.build
    self.failed = failed
    lastFailed = failed > 0 ? found?.at : nil
    stage = Mutex(failed >= Self.enough ? .bare : .unseen)
  }

  /// The app starts nothing and shows the bare page.
  public var isBare: Bool { stage.withLock { $0 == .bare } }

  /// The version that someone has opened last, which is this one once they've seen it.
  public var last: String? {
    stage.withLock { $0 == .unseen || $0 == .bare } ? before : build
  }

  /// Someone has opened this run of the app.
  public var isSeen: Bool { stage.withLock { $0 != .unseen } }

  /// Someone is opening it, or came back before it got there.
  public func seen(at now: Date) {
    move { $0 == .unseen || $0 == .left ? .opening : nil }.map { write($0, at: now) }
  }

  /// Someone went elsewhere, and the app was well enough to hear it.
  public func left() {
    move { $0 == .opening ? .left : nil }.map { write($0, at: lastFailed) }
  }

  /// The first page has been there for `stays`, and its thread was free all along.
  public func stayed() {
    move { $0 == .bare || $0 == .there ? nil : .there }.map { write($0, at: nil) }
  }

  /// From the bare page: an opening like any other. False when it was asked for already.
  public func tryAgain(at now: Date) -> Bool {
    guard let stage = move({ $0 == .bare ? .opening : nil }) else { return false }
    write(stage, at: now)
    return true
  }

  /// The stage it's now in, if it changed.
  private func move(_ next: (Stage) -> Stage?) -> Stage? {
    stage.withLock { stage in
      let new = next(stage)
      if let new { stage = new }
      return new
    }
  }

  private func write(_ stage: Stage, at now: Date?) {
    note.write(
      OpeningNote(
        build: build, failed: stage == .there ? 0 : failed, isOpening: stage == .opening, at: now
      ).data)
  }
}
