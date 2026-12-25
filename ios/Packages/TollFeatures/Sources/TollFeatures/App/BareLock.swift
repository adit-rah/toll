import AllPages
import Foundation
import LockInApp
import ManagedSettings
import Opening
import OpeningOnPhone
import PlainPages
import Promises
import SavedFiles
import Synchronization
import Trouble

/// The lock, as the bare page reaches it.
struct BareLock: BareDoor {
  func areAppsLocked() -> Bool {
    // Stands in for the lock's own answer until its way out is here.
    Saved.shieldNames.contains { name in
      let shield = ManagedSettingsStore(named: .init(name)).shield
      return shield.applications != nil || shield.applicationCategories != nil
        || shield.webDomains != nil || shield.webDomainCategories != nil
    }
  }

  func askTheLock(at now: Date) async -> UrgentAnyway.Ended? {
    switch await LockHere.app(phone: nil).send(.unlock(.urgent), at: now) {
    case .done(let status), .fromMorning(let status):
      status.hasNoTimerToLock ? .mayNotLock : .unlocked
    case .refused: nil
    }
  }

  func openAnyway(at now: Date) -> Date? {
    // It sets no timer yet, and the page says so.
    LockHere.openAll()
    return nil
  }
}

extension BareApp {
  static func here(after opening: OpeningWatch, again: @escaping () -> Void) -> BareApp {
    let about = AboutPhone.here
    return over(
      .didntOpen(
        times: opening.failed, last: opening.lastFailed, app: about.app, iOS: about.iOS,
        phone: about.kind), again)
  }

  /// The app is open and waits for a file.
  static func stuck(again: @escaping () -> Void) -> BareApp {
    let about = AboutPhone.here
    return over(
      .cantRead(at: Date(), app: about.app, iOS: about.iOS, phone: about.kind), again)
  }

  private static func over(_ snag: Snag, _ again: @escaping () -> Void) -> BareApp {
    BareApp(
      AllPages.bare, at: AllPages.barePage, door: BareLock(), phone: PlainPhone(), snag: snag,
      clock: { Date() }, calendar: .autoupdatingCurrent, again: again)
  }

  /// `new-bare`, with apps locked, or `new-bare-open` without. Nil when the launch asked for neither.
  static let forRender: BareApp? = {
    let asked = CommandLine.arguments
    guard let flag = asked.firstIndex(of: "-TollDemo"), asked.indices.contains(flag + 1),
      ["new-bare", "new-bare-open"].contains(asked[flag + 1])
    else { return nil }
    let evening = Date(timeIntervalSince1970: 1_798_068_000)
    return BareApp(
      AllPages.bare, at: AllPages.barePage,
      door: DrawnLock(isLocked: asked[flag + 1] == "new-bare"), phone: PlainPhone(),
      snag: .didntOpen(
        times: 2, last: evening, app: "1.0.0 (1)", iOS: "26.5", phone: "iPhone18,1"),
      clock: { evening }, calendar: Calendar(identifier: .gregorian), again: {})
  }()
}

/// For a picture. "It's urgent" opens it with no timer.
private final class DrawnLock: BareDoor {
  private let isLocked: Mutex<Bool>
  init(isLocked: Bool) { self.isLocked = Mutex(isLocked) }
  func areAppsLocked() -> Bool { isLocked.withLock { $0 } }
  func askTheLock(at now: Date) async -> UrgentAnyway.Ended? { nil }
  func openAnyway(at now: Date) -> Date? {
    isLocked.withLock { $0 = false }
    return nil
  }
}
