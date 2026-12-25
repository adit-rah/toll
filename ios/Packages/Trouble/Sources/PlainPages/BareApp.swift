import Foundation
import Observation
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
  /// The button that's at work.
  public private(set) var busy: String?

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
    let locked = await urgent.areAppsLocked()
    isLocked = locked
    if locked != false { mayNotLock = false }
    hasLooked = true
  }

  public var page: Page? { journey?.page(snapshot).map(withoutQuestions) }

  public func tap(_ button: String) async {
    guard busy == nil else { return }
    busy = button
    defer { busy = nil }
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
          let opening = Task { await openApps() }
          _ = await atMost(Self.callWaits, waiting: { await opening.value })
        } else {
          await openApps()
        }
      case .send(.own(let command)) where command == Self.again: tryAgain()
      case .go(let page): journey?.go(page, snapshot)
      case .back: journey?.back()
      case .close: journey?.close()
      case .call(let number): dial("tel", number)
      case .text(let number): dial("sms", number)
      case .openLink(let link): phone.open(link)
      case .share(.report(let lines)): phone.share(lines)
      case .send, .ask, .share, .fade: break
      }
    }
  }

  private static let again = try? OwnCommand("app", "tryAgain")

  private func openApps() async {
    switch await urgent.open(at: clock()) {
    case .unlocked: (isLocked, mayNotLock) = (false, false)
    case .mayNotLock: (isLocked, mayNotLock) = (false, true)
    case .cantTell: (isLocked, mayNotLock) = (nil, false)
    }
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
    case .send, .go, .back, .close, .ask, .share, .fade: false
    }
  }
}
