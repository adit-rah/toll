import Foundation
import Promises
import Start
import TellUsPages

/// What a letter to us may say about the app itself. It keeps nothing: what someone writes is only on
/// the page until they send it.
@MainActor public final class TellUsKeeper: MadePart {
  public var changed: () -> Void = {}
  private let about: ThisApp

  public convenience init(_ context: PartContext) {
    self.init(.here { Bundle.main.object(forInfoDictionaryKey: $0) as? String })
  }

  init(_ about: ThisApp) { self.about = about }

  public func fill(_ snapshot: inout Snapshot) {
    snapshot.own[.thisApp] = about
    TellUs.tellMessages(&snapshot)
  }

  public func carryOut(_ command: AppCommand, at now: Date) async -> PartAnswer? { nil }
  public func forget() {}
}

extension ThisApp {
  static func here(_ info: (String) -> String?) -> ThisApp {
    let version = ProcessInfo.processInfo.operatingSystemVersion
    let patch = version.patchVersion > 0 ? ".\(version.patchVersion)" : ""
    let build = info("CFBundleVersion").map { " (\($0))" } ?? ""
    return ThisApp(
      app: (info("CFBundleShortVersionString") ?? "?") + build,
      iOS: "\(version.majorVersion).\(version.minorVersion)\(patch)",
      address: info("TollSupportEmail").flatMap { $0.isEmpty ? nil : $0 })
  }
}
