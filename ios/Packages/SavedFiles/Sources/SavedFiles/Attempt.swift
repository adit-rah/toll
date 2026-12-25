import Foundation

/// A mark beside a file while it's read in a way that could go wrong: through a step from an older
/// version, or around something broken. Were the app to stop there, it would stop at every opening. So
/// a mark that's found twice, from two runs of the same version, means the file is left alone until the
/// next version. Once isn't enough, since iPhone ends apps for its own reasons.
struct Attempt {
  /// One run of one version of the app.
  struct Run: Codable, Sendable, Equatable {
    var build: String
    var id: Int32

    static let this = Run(
      build: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "",
      id: ProcessInfo.processInfo.processIdentifier)
  }
  private struct Mark: Codable, Equatable {
    var run: Run
    /// Runs that began, this one too, and as far as anyone knows never came to an end.
    var times = 1
  }

  let run: Run
  let mark: URL
  let opens: Saved.Opens
  let disk: any Disk

  /// False when it has stopped the app often enough. On a full disk there's no mark, and it's tried.
  func begin() -> Bool {
    var mine = Mark(run: run)
    if case .data(let data) = disk.look(at: mark),
      let found = try? JSONDecoder().decode(Mark.self, from: data), found.run.build == run.build
    {
      // Another reader in this same run.
      if found.run == run { return true }
      guard found.times < Numbers.mostStops else { return false }
      mine.times = found.times + 1
    }
    if let data = try? JSONEncoder().encode(mine) {
      try? disk.put(data, at: mark, opens: opens, inBackup: false)
    }
    return true
  }

  func end() { try? disk.remove(mark) }
}
