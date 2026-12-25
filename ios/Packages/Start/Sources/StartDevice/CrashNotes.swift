#if os(iOS)
  import Foundation
  import MetricKit
  import Trouble

  /// What iPhone itself has noted about this app stopping. It's read when a page may need it, stays on
  /// the iPhone, and is in a report only when someone shares one.
  final class CrashNotes: NSObject, MXMetricManagerSubscriber, Sendable {
    private static let listener = CrashNotes()

    /// iPhone keeps notes only for an app that listens, so this has to have been called before a crash.
    static func listen() { MXMetricManager.shared.add(listener) }

    static func newest() -> TroubleDesk.Crashes? {
      let notes = MXMetricManager.shared.pastDiagnosticPayloads
        .filter { $0.crashDiagnostics?.isEmpty == false }
        .sorted { $0.timeStampEnd < $1.timeStampEnd }
      guard let first = notes.first, let last = notes.last, let crash = last.crashDiagnostics?.last
      else { return nil }
      return TroubleDesk.Crashes(
        times: notes.reduce(0) { $0 + ($1.crashDiagnostics?.count ?? 0) },
        first: first.timeStampBegin, last: last.timeStampEnd,
        frames: CrashFrames.top(of: crash.callStackTree.jsonRepresentation()))
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {}
  }
#endif
