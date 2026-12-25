import Foundation

/// The three things a report says about the iPhone it's from.
public struct AboutPhone: Sendable {
  public let app: String
  public let iOS: String
  /// "iPhone18,1", as Apple numbers them. The name someone gave it is never asked for.
  public let kind: String

  #if os(iOS)
    public static var here: AboutPhone {
      func info(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "?"
      }
      let version = ProcessInfo.processInfo.operatingSystemVersion
      let patch = version.patchVersion > 0 ? ".\(version.patchVersion)" : ""
      return AboutPhone(
        app: "\(info("CFBundleShortVersionString")) (\(info("CFBundleVersion")))",
        iOS: "\(version.majorVersion).\(version.minorVersion)\(patch)", kind: model)
    }

    private static var model: String {
      var system = utsname()
      guard uname(&system) == 0 else { return "?" }
      return withUnsafeBytes(of: &system.machine) {
        String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
      }
    }
  #endif
}
