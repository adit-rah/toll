#if os(iOS)
  import Foundation

  /// Whether this process may read what tells one start of the iPhone from the next, and the counter
  /// that setting the clock doesn't move. The id itself never leaves the phone.
  public enum BootSession {
    /// The id, or iPhone's error number.
    public static func id() -> (id: String?, error: Int32) {
      var size = 0
      guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 0 else {
        return (nil, errno)
      }
      var bytes = [UInt8](repeating: 0, count: size)
      guard sysctlbyname("kern.bootsessionuuid", &bytes, &size, nil, 0) == 0 else {
        return (nil, errno)
      }
      return (String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self), 0)
    }

    /// Zero when the counter was read, or iPhone's error number.
    public static func counterError() -> Int32 {
      var spec = timespec()
      return clock_gettime(CLOCK_MONOTONIC_RAW, &spec) == 0 ? 0 : errno
    }
  }
#endif
