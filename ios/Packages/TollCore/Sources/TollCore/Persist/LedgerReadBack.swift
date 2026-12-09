import Foundation

/// How many nights brought back from the ledger Health's sleep was last read back for (D143). In
/// the App Group beside the night log and out of backups like it (D131): a phone restored from a
/// backup starts the night log again, so it must read Health back again too, which a count kept in
/// backed-up defaults would stop. Only the app reads and writes it.
public struct LedgerReadBack: Sendable {
  public let url: URL

  public init(url: URL = AppGroup.file("ledger-readback.txt")) {
    self.url = url
  }

  /// 0 when there's none or it can't be read: at worst Health is read back once more.
  public var done: Int {
    (try? String(contentsOf: url, encoding: .utf8))
      .flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
  }

  public func set(_ count: Int) {
    try? Data(String(count).utf8).write(to: url, options: .atomic)
    AppGroup.keepOutOfBackup(url)
  }
}
