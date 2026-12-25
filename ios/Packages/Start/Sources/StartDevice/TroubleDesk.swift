import Foundation
import Keeping
import Promises
import SavedFiles
import Start
import Synchronization
import Trouble

/// What's wrong with the app itself, gathered from the parts that notice. It looks at names, sizes and
/// numbers, and never into a file.
final class TroubleDesk: TroublePart {
  private struct State {
    var crashes: Fault?
    var frames: [String] = []
    var files: [Snag.File] = []
    var told: Told?
  }
  struct Crashes: Sendable {
    var times: Int
    var first: Date
    var last: Date
    var frames: [String]
  }

  private let folders: Folders?
  private let store: SavedStore<Told>?
  private let unsaved: @Sendable () -> [Unsaved]
  private let lost: @Sendable () -> [Lost]
  private let crashes: @Sendable () -> Crashes?
  private let about: (app: String, iOS: String, phone: String)
  private let state = Mutex(State())

  init(
    folders: Folders?, unsaved: @escaping @Sendable () -> [Unsaved],
    lost: @escaping @Sendable () -> [Lost],
    crashes: @escaping @Sendable () -> Crashes? = { nil },
    about: (app: String, iOS: String, phone: String), disk: any Disk = PhoneDisk()
  ) {
    self.folders = folders
    self.unsaved = unsaved
    self.lost = lost
    self.crashes = crashes
    self.about = about
    store = folders.flatMap {
      SavedStore(.told, in: $0.kept, format: Format(new: Told()), disk: disk)
    }
  }

  private func faults(_ state: State) -> [Fault] {
    unsaved().map {
      Fault(
        .notSaved, file: $0.file, error: $0.error, since: $0.since, last: $0.last, times: $0.tries)
    } + lost().map { Fault(.lost, file: $0.file, since: $0.at, last: $0.at) }
      + (state.crashes.map { [$0] } ?? [])
  }

  func snag() -> Snag? {
    let state = state.withLock { $0 }
    return .report(
      faults(state), files: state.files, frames: state.frames,
      known: Set(Saved.all.map(\.file.id)), app: about.app, iOS: about.iOS, phone: about.phone)
  }

  func toTell(at now: Date, in calendar: Calendar, isNight: Bool) -> Snag.What? {
    let state = state.withLock { $0 }
    // Until it's known what they've been told, they may have been told this.
    return state.told?.next(of: faults(state), at: now, in: calendar, isNight: isNight)?.what
  }

  func heard(at now: Date) async {
    let heard = state.withLock { state in
      var told = state.told ?? Told()
      told.heard(faults(state), at: now)
      state.told = told
      return told
    }
    // When it can't be saved it's still so until the app closes.
    store?.write(heard)
  }

  func look() async {
    let known = state.withLock { $0.told != nil }
    let told = known ? nil : store?.read()
    let files = (folders?.sizes() ?? []).map { Snag.File(name: $0.name, bytes: $0.bytes) }
    let crashes = crashes()
    state.withLock { state in
      switch told {
      case .value(let value), .part(let value, _): state.told = state.told ?? value
      case .nothing, .unreadable: state.told = state.told ?? Told()
      // Asked again at the next look.
      case .shut, .newer, nil: break
      }
      state.files = files
      state.frames = crashes?.frames ?? []
      state.crashes = crashes.map {
        Fault(.crashed, since: $0.first, last: $0.last, times: $0.times)
      }
    }
  }
}
