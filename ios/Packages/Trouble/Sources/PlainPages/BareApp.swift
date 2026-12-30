import Foundation
import Observation
import Pages
import Promises
import StageRules
import Trouble

/// What only iPhone does for a bare page.
@MainActor public protocol BarePhone: AnyObject {
  func open(_ link: URL)
  func share(_ lines: [String])
}

/// All of the app that runs when the last openings failed: the bare page and what it leads to. No part
/// of the app is started, and no file is read.
@MainActor @Observable public final class BareApp {
  /// How long a call waits for apps to be opened first.
  static let callWaits: TimeInterval = 0.5

  private let urgent: UrgentAnyway
  private let phone: any BarePhone
  private let clock: @Sendable () -> Date
  private let calendar: Calendar
  private let snag: Snag
  private let tryAgain: () -> Void
  private var journey: Journey?
  /// What iPhone last said. Nil until it has, or when it doesn't.
  private var isLocked: Bool?
  private var mayNotLock = false
  /// Whether iPhone has had its time to say. Until then only the title is drawn, so nothing moves.
  public private(set) var hasLooked = false
  /// The buttons that are at work. The others stay free: help can't wait for "It's urgent".
  public private(set) var busy: Set<String> = []
  private var opening: Task<Void, Never>?
  private var openings = 0

  /// `features` has the bare page and help, and `again` starts the app as ever.
  public init(
    _ features: FeatureList, at page: PageID, door: some BareDoor, phone: any BarePhone,
    snag: Snag, clock: @escaping @Sendable () -> Date, calendar: Calendar,
    again: @escaping () -> Void
  ) {
    urgent = UrgentAnyway(door)
    self.phone = phone
    self.clock = clock
    self.calendar = calendar
    self.snag = snag
    tryAgain = again
    journey = Journey(features, at: page, snapshot)
  }

  /// At the start, whenever someone comes back, and now and then while the page is there.
  public func look() async {
    let before = openings
    // Asked side by side, so that "It's urgent" isn't kept waiting by one after the other.
    async let asked = urgent.areAppsLocked()
    async let saved = urgent.isSavedShut()
    let (locked, savedShut) = (await asked, await saved)
    // Just after a restart iPhone may find no shields before it has them back, so "unlocked" is
    // said only when what's saved is surely open too. Once this page has opened them, that's old.
    let isDoubted = locked == false && openings == 0 && savedShut != false
    hasLooked = true
    // Apps are being opened, or were since: what was seen before that is old.
    guard opening == nil, before == openings else { return }
    isLocked = isDoubted ? nil : locked
    if locked != false { mayNotLock = false }
  }

  public var page: Page? { journey?.page(snapshot).map(withoutQuestions) }

  public func tap(_ button: String) async {
    guard busy.insert(button).inserted else { return }
    defer { busy.remove(button) }
    await carryOut(.tap(button))
  }

  public func goBack() { journey?.back() }

  private func carryOut(_ input: PageInput) async {
    guard let steps = journey?.tap(input, snapshot) else { return }
    for (index, step) in steps.enumerated() {
      switch step {
      case .send(.lock(.unlock(.urgent))):
        if steps[(index + 1)...].contains(where: \.leavesTheApp) {
          // Nothing stands between someone and a call.
          let opening = openApps()
          _ = await atMost(Self.callWaits, waiting: { await opening.value })
        } else {
          await openApps().value
        }
      case .send(.own(let command)) where command == Self.again:
        // The app's own lock isn't started beside one that's still opening apps.
        await opening?.value
        tryAgain()
      case .go(let page): journey?.go(page, snapshot)
      case .back: journey?.back()
      case .close: journey?.close()
      case .call(let number): dial("tel", number)
      case .text(let number): dial("sms", number)
      case .openLink(let link): phone.open(link)
      case .share(.report(let lines)): phone.share(lines)
      case .send, .ask, .chooseApps, .share, .fade, .listen, .stopListening: break
      }
    }
  }

  private static let again = try? OwnCommand("app", "tryAgain")

  /// Asked again while it's at it, it's the same one.
  private func openApps() -> Task<Void, Never> {
    if let opening { return opening }
    openings += 1
    let new = Task {
      switch await urgent.open(at: clock()) {
      case .unlocked: (isLocked, mayNotLock) = (false, false)
      case .mayNotLock: (isLocked, mayNotLock) = (false, true)
      case .cantTell: (isLocked, mayNotLock) = (nil, false)
      }
      opening = nil
    }
    opening = new
    return new
  }

  private func dial(_ scheme: String, _ number: String) {
    let digits = number.filter { $0.isNumber || $0 == "+" }
    if let link = URL(string: "\(scheme):\(digits)") { phone.open(link) }
  }

  /// A page has to be given one, and the bare page draws none.
  private static let noSky = SkyPlace(
    city: "", latitude: 0, longitude: 0, timeZone: "GMT", snowyWinters: false)

  /// Everything a page may read here. It knows whether apps are locked, and nothing else.
  private var snapshot: Snapshot {
    let now = clock()
    let state: LockState =
      switch isLocked {
      case true?: .locked(Locked(since: now))
      case false?: .open
      case nil: .broken(.filesUnusable)
      }
    return Snapshot(
      now: now, calendar: calendar,
      lock: LockStatus(
        state, span: nil, apps: 0, unlocksLeft: nil, version: 0, hasNoTimerToLock: mayNotLock),
      sky: Self.noSky, snag: snag)
  }

  /// A button that only asks iPhone something leads nowhere here, so it isn't drawn.
  private func withoutQuestions(_ page: Page) -> Page {
    func works(_ button: PageButton) -> Bool {
      guard var trial = journey else { return false }
      let steps = trial.tap(.tap(button.id), snapshot)
      return !steps.allSatisfy { if case .ask = $0 { true } else { false } }
        && !steps.contains {
          if case .go(let target) = $0 { !trial.has(target, snapshot) } else { false }
        }
    }
    return Page(
      page.id, page.layout, wayOut: page.wayOut, title: page.title, lead: page.lead,
      parts: page.parts.filter { if case .button(let one) = $0 { works(one) } else { true } },
      main: page.main.flatMap { works($0) ? $0 : nil }, others: page.others.filter(works),
      light: page.light, finePrint: page.finePrint)
  }
}

extension Journey {
  /// Whether anyone draws this page.
  fileprivate func has(_ page: PageID, _ now: Snapshot) -> Bool {
    var there = self
    there.go(page, now)
    return there.pageID == page
  }
}

extension PageStep {
  fileprivate var leavesTheApp: Bool {
    switch self {
    case .call, .text, .openLink: true
    case .send, .go, .back, .close, .ask, .chooseApps, .share, .fade, .listen, .stopListening: false
    }
  }
}
