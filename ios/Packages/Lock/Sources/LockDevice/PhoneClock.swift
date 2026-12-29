import Foundation
import LockRules

#if canImport(Darwin)
  import Darwin
#else
  import Glibc
#endif

/// Seconds since the phone started, asleep or not. Setting the clock doesn't change them.
enum PhoneClock {
  static func ticks() -> Ticks? {
    var spec = timespec()
    #if canImport(Darwin)
      guard clock_gettime(CLOCK_MONOTONIC_RAW, &spec) == 0 else { return nil }
    #else
      guard clock_gettime(CLOCK_BOOTTIME, &spec) == 0 else { return nil }
    #endif
    return Ticks(boot: boot, seconds: Double(spec.tv_sec) + Double(spec.tv_nsec) / 1e9)
  }

  /// Both at the same moment. The program can be held up between the two, and then they're read again:
  /// apart, they say that somebody set the clock.
  static func now() -> (ticks: Ticks?, date: Date) {
    while true {
      let (before, date, after) = (ticks(), Date(), ticks())
      guard let before, let after, after.seconds - before.seconds > 0.1 else {
        return (after, date)
      }
    }
  }

  /// New at every start of the phone. The time it started (`kern.boottime`) won't do: Apple moves it
  /// whenever the clock is set, so a clock set back would look like a restart.
  static let boot: String? = {
    #if canImport(Darwin)
      var size = 0
      guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 else {
        return nil
      }
      var text = [CChar](repeating: 0, count: size)
      guard sysctlbyname("kern.bootsessionuuid", &text, &size, nil, 0) == 0 else { return nil }
      let boot = String(
        decoding: text.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
      return boot.isEmpty ? nil : boot
    #else
      return try? String(contentsOfFile: "/proc/sys/kernel/random/boot_id", encoding: .utf8)
        .trimmingCharacters(in: .whitespacesAndNewlines)
    #endif
  }()
}
