import Foundation
import Promises
import SavedFiles
import SetupPages
import Start

/// What's kept of windows. A field added later has to be optional, so that an older file still opens.
public struct WindowKept: Codable, Sendable, Equatable {
  public var window: WindowID

  public init(window: WindowID) {
    self.window = window
  }
}

/// The window someone chose, for everything that draws one. Only the free ones can be chosen.
public final class WindowKeeper: MadePart {
  public var changed: () -> Void = {}
  private let file: AnswersFile<WindowKept>?
  private var chosen: WindowID?
  private var isRead = false

  public init(_ context: PartContext) {
    file = context.kept.flatMap { AnswersFile(.view, kept: $0, files: context.files) }
  }

  public func fill(_ snapshot: inout Snapshot) {
    read()
    if let chosen, Setup.free.contains(chosen) { snapshot.window = chosen }
  }

  /// Nil for what isn't taken, so the page is told that it failed.
  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? {
    guard case .window(let asked) = command else { return nil }
    switch asked {
    case .use(let id), .choseFree(let id): return choose(id) ? .done : nil
    case .tryTonight, .buy, .restore, .movingDetails, .setSky: return nil
    }
  }

  public func forget() {
    chosen = nil
    isRead = false
  }

  private func choose(_ id: WindowID) -> Bool {
    guard Setup.free.contains(id) else { return false }
    read()
    // A broken or newer file is never written over. One that can't be opened yet gets this later.
    if !isRead, let file, !file.isUnseen { return false }
    chosen = id
    file?.keep(WindowKept(window: id))
    return true
  }

  private func read() {
    guard !isRead, let file else { return }
    switch file.read() {
    case .none: isRead = true
    case .kept(let held):
      chosen = held.window
      isRead = true
    case .unread: break
    }
  }
}
