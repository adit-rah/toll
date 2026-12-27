import Foundation
import Synchronization

@testable import LockDevice

/// A phone written to a folder, to be opened by another version's code.
struct Carried: Codable {
  struct Timer: Codable {
    var start: DateComponents
    var end: DateComponents
    var repeats: Bool
    var warning: Int?
  }
  var files: [String: Data]
  var shields: [String]
  var timers: [String: Timer]
  var now: Date
  var ticks: Double?
}

extension Someone {
  func save(to url: URL) throws {
    let held = iPhone.state.withLock { $0 }
    let carried = Carried(
      files: held.files, shields: Array(held.shields),
      timers: held.timers.mapValues {
        .init(start: $0.start, end: $0.end, repeats: $0.repeats, warning: $0.warning)
      }, now: now, ticks: held.ticks)
    try? FileManager.default.removeItem(at: url)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: iPhone.folder, to: url.appendingPathComponent("folder"))
    try JSONEncoder().encode(carried).write(to: url.appendingPathComponent("phone.json"))
  }
}

extension Someone {
  /// The phone as `save` left it, opened by this version.
  func take(from url: URL) throws {
    let carried = try JSONDecoder().decode(
      Carried.self, from: Data(contentsOf: url.appendingPathComponent("phone.json")))
    let folder = url.appendingPathComponent("folder")
    for name in try FileManager.default.contentsOfDirectory(atPath: folder.path) {
      try? FileManager.default.removeItem(at: iPhone.folder.appendingPathComponent(name))
      try FileManager.default.copyItem(
        at: folder.appendingPathComponent(name), to: iPhone.folder.appendingPathComponent(name))
    }
    iPhone.set {
      $0.files = carried.files
      $0.ticks = carried.ticks ?? 0
      $0.shields = Set(carried.shields)
      $0.timers = carried.timers.mapValues {
        var hours = TimerHours(start: $0.start, end: $0.end, repeats: $0.repeats)
        hours.warning = $0.warning
        return hours
      }
    }
    now = carried.now
  }
}
