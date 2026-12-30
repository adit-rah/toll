import PhoneTestDevice
import RunningApp
import Stage
import SwiftUI

/// What the app is handed while something in it isn't finished: the developers' page, the list of what
/// can be tried, and the phone test.
@MainActor public struct Developers {
  private let tries: TryList

  /// `lock` is the page to try the lock on. Only the app loads the lock, so it brings the page.
  public init(timeZone: String, now: @escaping @Sendable () -> Date, lock: AnyView?) {
    tries = TryList(timeZone: timeZone, now: now, lock: lock)
  }

  /// Before the app's own start.
  public static func start() { PhoneTestLaunch.resume() }

  public var list: AnyView { AnyView(tries) }

  public func page(_ host: any StageHost) -> AnyView {
    AnyView(DeveloperPage(host: host, tries: tries))
  }
}

extension View {
  public func developersListening() -> some View { phoneTestListening(testParts) }
}

/// The phone test's way to the lock and to deleting: the same ones the screens use.
@MainActor let testParts = RealParts(
  lock: { await AppRun.parts()?.lock },
  erase: { await AppRun.deleteEverything(at: $0) })
