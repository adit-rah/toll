import EarlierFiles
import Foundation
import Promises

/// The earlier app's files, where it left them. They're opened and never changed.
public struct EarlierFolder: Sendable {
  private let shared: URL
  private let disk: any Disk

  public init(shared: URL, disk: any Disk = PhoneDisk()) {
    self.shared = shared
    self.disk = disk
  }

  public enum Found: Sendable, Equatable {
    /// The earlier app was never here.
    case nothing
    /// It was, and its file can't be opened now. Apps may be locked: change nothing and ask again.
    case shut
    case app(EarlierApp, wasEnded: Bool)
    /// It was here, and its file is gone or can't be read. It's the same person: `nights` still come
    /// over, and apps and times have to be asked for. Apps may still be locked.
    case lost(wasEnded: Bool)
  }

  /// `copies` are the nights the Keychain has, nil when it doesn't answer. That costs only the copies:
  /// what's in the folder is read all the same.
  public func read(copies: [String]?, in calendar: Calendar) -> Found {
    let copies = copies ?? []
    let wasEnded = file(EarlierNames.ended) != .nothing
    switch file(EarlierNames.state) {
    case .shut: return .shut
    case .data(let data):
      if case .app(let app) = EarlierReading(data) { return .app(app, wasEnded: wasEnded) }
      return .lost(wasEnded: wasEnded)
    case .nothing:
      guard let names = disk.names(in: shared) else { return .shut }
      let hasNights = copies.contains {
        EarlierNights.read(year: $0, in: calendar)?.isEmpty == false
      }
      return hasNights || names.contains(where: isTheEarlierApps)
        ? .lost(wasEnded: wasEnded) : .nothing
    }
  }

  /// Every night, from the log and from the copies the Keychain has. Nil when the log can't be opened
  /// now, so nobody takes "not yet" for "none".
  public func nights(copies: [String]?, in calendar: Calendar) -> [NightRecord]? {
    let years = (copies ?? []).compactMap { EarlierNights.read(year: $0, in: calendar) }.flatMap(
      \.self)
    switch file(EarlierNames.nights) {
    case .shut: return nil
    case .nothing: return EarlierNights.merged([], years)
    case .data(let log): return EarlierNights.merged(EarlierNights.read(log: log), years)
    }
  }

  private func isTheEarlierApps(_ name: String) -> Bool {
    Saved.owner(ofFileNamed: name, in: .shared)?.age == .earlier
  }

  private func file(_ name: String) -> OnDisk { disk.look(at: shared.appendingPathComponent(name)) }
}
