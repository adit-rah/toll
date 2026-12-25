import SwiftUI
import UIKit

/// Counts how often the clocks redraw and whether the main thread ever has a moment free.
public enum Probe {
  nonisolated(unsafe) public static var redraws = [0, 0]
  nonisolated(unsafe) static var beats = 0
  nonisolated(unsafe) static var still = false

  public static func value(_ flag: String) -> String? {
    let all = CommandLine.arguments
    guard let at = all.firstIndex(of: flag), all.indices.contains(at + 1) else { return nil }
    return all[at + 1]
  }
  public static let outer = value("-outer") ?? "none"
  public static let inner = value("-inner") ?? "none"
  public static let wrap = value("-wrap") ?? "plain"

  public static func add(_ slot: Int) { redraws[slot] += 1 }

  /// Ten beats a second when the main thread is free, and none while it isn't.
  public static let start: Void = {
    let every = Double(value("-every") ?? "2") ?? 2
    let looks = Int(value("-looks") ?? "2") ?? 2
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("probe.txt")
    Thread.detachNewThread {
      var said = ""
      for look in 1...looks {
        let (beatsBefore, before) = (beats, redraws)
        for _ in 0..<Int(every * 10) {
          DispatchQueue.main.async { beats += 1 }
          Thread.sleep(forTimeInterval: 0.1)
        }
        DispatchQueue.main.async {
          MainActor.assumeIsolated { still = UIAccessibility.isReduceMotionEnabled }
        }
        let line =
          "\(Int(Double(look) * every))s: \(beats - beatsBefore)/\(Int(every * 10)) beats, "
          + "outer \(redraws[0] - before[0]), inner \(redraws[1] - before[1])"
          + (still ? ", reduced" : "")
        said += line + "\n"
        try? Data(said.utf8).write(to: file)
      }
      try? Data((said + "end\n").utf8).write(to: file)
    }
  }()
}

public struct ProbeSteady: TimelineSchedule {
  let step: Double

  public func entries(from start: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
    var next = start
    return AnyIterator {
      let now = next
      next = now.addingTimeInterval(step)
      return now
    }
  }
}

public struct ProbeClock<Content: View>: View {
  let kind: String
  let slot: Int
  let content: (Date) -> Content

  public init(_ kind: String, _ slot: Int, @ViewBuilder content: @escaping (Date) -> Content) {
    self.kind = kind
    self.slot = slot
    self.content = content
  }

  public var body: some View {
    switch kind {
    case "minute": TimelineView(.everyMinute) { draw($0.date) }
    case "now": TimelineView(.periodic(from: .now, by: 1)) { draw($0.date) }
    case "fixed":
      TimelineView(.periodic(from: Date(timeIntervalSince1970: 1_798_000_000), by: 1)) {
        draw($0.date)
      }
    case "steady": TimelineView(ProbeSteady(step: 1)) { draw($0.date) }
    case "frames": TimelineView(.animation(minimumInterval: 1 / 15)) { draw($0.date) }
    default: draw(Date())
    }
  }

  private func draw(_ date: Date) -> Content {
    Probe.add(slot)
    return content(date)
  }
}
