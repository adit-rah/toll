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
    /// Nothing in its file can be read. `usual` is from the last night it recorded, if there is one,
    /// and the apps have to be chosen again. Apps may still be locked.
    case unreadable(usual: UsualHours?, wasEnded: Bool)
  }

  public func read(in calendar: Calendar) -> Found {
    let wasEnded = file(EarlierNames.ended) != .nothing
    switch file(EarlierNames.state) {
    case .nothing: return .nothing
    case .shut: return .shut
    case .data(let data):
      if case .app(let app) = EarlierReading(data) { return .app(app, wasEnded: wasEnded) }
      let log = log()
      return .unreadable(
        usual: log.flatMap { EarlierNights.usual(from: $0, in: calendar) }, wasEnded: wasEnded)
    }
  }

  /// Every night, from the log and from the copies the Keychain has. Nil when the log can't be opened
  /// now, so nobody takes "not yet" for "none".
  public func nights(copies: [String], in calendar: Calendar) -> [NightRecord]? {
    guard file(EarlierNames.nights) != .shut else { return nil }
    let years = copies.compactMap { EarlierNights.read(year: $0, in: calendar) }
    return EarlierNights.merged(
      log().map(EarlierNights.read(log:)) ?? [], years.flatMap(\.self))
  }

  private func log() -> Data? {
    if case .data(let data) = file(EarlierNames.nights) { data } else { nil }
  }

  private func file(_ name: String) -> OnDisk { disk.look(at: shared.appendingPathComponent(name)) }
}
