import Foundation

/// The windows DeviceActivity was last asked to monitor, as clock times only, beside the state file
/// but readable before the first unlock after a restart (D130). A wake after a night's end that
/// can't open the state, and can't read DeviceActivity's names either, still knows whether a night
/// may be on. Written by whoever registers the schedules (the app, the monitor, the block screen's
/// buttons), never by ShieldConfig. It holds no place and nothing about the person but their hours.
public struct WindowsFile: Sendable {
  public let url: URL

  public init(url: URL = AppGroup.file("windows.json")) {
    self.url = url
  }

  /// Replaced whole, without data protection, so it opens before the first unlock.
  public func write(_ windows: [TimeWindow]) {
    guard let data = try? JSONEncoder().encode(Contents(windows: windows)) else { return }
    #if canImport(Darwin)
      try? data.write(to: url, options: [.atomic, .noFileProtection])
    #else
      try? data.write(to: url, options: .atomic)
    #endif
  }

  /// Nil when there's no file or it can't be read in full: a list missing a window could lift a
  /// night that's on, so it's all or nothing.
  public func read() -> [TimeWindow]? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    return (try? JSONDecoder().decode(Contents.self, from: data))?.windows
  }

  struct Contents: Codable {
    var windows: [TimeWindow]

    enum CodingKeys: String, CodingKey { case windows }

    init(windows: [TimeWindow]) {
      self.windows = windows
    }

    init(from decoder: Decoder) throws {
      let c = try decoder.container(keyedBy: CodingKeys.self)
      windows = try c.decode([TimeWindow].self, forKey: .windows)
    }
  }
}
