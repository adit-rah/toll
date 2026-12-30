import Next
import Observation
import Opening
import OpeningOnPhone
import PlainPages
import RunningApp
import StartDevice
import UIKit

/// How this run of the app begins: as ever, or with the bare page and nothing else.
///
/// Skipping the start loses no wake: the lock's timers wake its own extension, and nothing here
/// listens for a notification.
@MainActor @Observable public final class Launch {
  static let here = Launch()

  /// Nil for a render, which opens as often as it likes.
  private let opening = CommandLine.arguments.contains("-TollDemo") ? nil : ThisOpening.watch
  /// The bare page, until someone tries again.
  private(set) var bare: BareApp?

  /// The very first line of the app.
  public static func begin() { _ = here }

  private init() {}

  /// iPhone woke the app to do what waits. It does nothing while the app is the bare page.
  public static func woken() async { await AppRun.woken(clock: { Date() }) }

  func handedOver() {
    guard let opening else { return start() }
    ThisOpening.lookAgain()
    hear(opening)
    guard opening.isBare else { return start() }
    bare = .here(after: opening) { [weak self] in
      guard opening.tryAgain(at: Date()) else { return }
      self?.start()
      self?.bare = nil
    }
  }

  /// The first page is there. Called off when it goes, or the app does. A page that's drawn over a
  /// thread that never comes free isn't there.
  func firstPageStays() async -> Bool {
    guard let opening, await opening.watchThread() else { return false }
    // Not in the task of the page, which is called off when it goes.
    Task(priority: .utility) { await AppRun.tidy(at: Date()) }
    return true
  }

  /// Coming to the front and leaving it, which a hung app never hears.
  private func hear(_ opening: OpeningWatch) {
    func when(_ name: Notification.Name, _ tell: @escaping @Sendable () -> Void) {
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { _ in tell() }
    }
    when(UIScene.willEnterForegroundNotification) { opening.seen(at: Date()) }
    when(UIScene.didActivateNotification) { opening.seen(at: Date()) }
    when(UIScene.willDeactivateNotification) { opening.left() }
    when(UIApplication.willTerminateNotification) { opening.left() }
  }

  /// Everything the app does as it starts.
  private func start() {
    let start = ThisOpening.start
    Developers.start()
    AppRun.resume(
      stopPlaces: {
        await PlaceMonitor.shared.stopWatching()
        return true
      },
      placeNames: { await PlaceMonitor.shared.names() },
      stopNamed: {
        await PlaceMonitor.shared.stopWatching($0)
        return true
      },
      lock: .here, asks: .here, isOpened: { [opening] in opening?.isSeen ?? true },
      isAhead: start.isAhead, age: start.age, at: start.at,
      clock: { Date() })
  }
}
