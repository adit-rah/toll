import Pages
import Promises
import Words

extension PageID {
  /// Also what the lock's settings open.
  public static let otherWays = PageID("other-ways")
  public static let lockWhenSleeping = PageID("lock-when-sleeping")
  public static let lockWhenCharging = PageID("lock-when-charging")
}

/// Where else the lock can be reached from. iPhone lets the app set none of these up, so each says
/// how.
public enum OtherWays: Feature {
  public static let pages: [PageID] = [.otherWays, .lockWhenSleeping, .lockWhenCharging]

  public struct State: Sendable, Equatable {}

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = OtherWaysWords()
    return switch id {
    case .lockWhenSleeping:
      steps(id, words.whenSleepTurnsOn, words.sleepSteps)
    case .lockWhenCharging:
      steps(id, words.whenCharging, words.chargingSteps)
    default: list(words)
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    // Once apps are locked, a phone left face up goes dark.
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    return switch input {
    case .tap("sleeping"): [.go(.lockWhenSleeping)]
    case .tap("charging"): [.go(.lockWhenCharging)]
    default: []
    }
  }

  private static func list(_ words: OtherWaysWords) -> Page {
    let rows = [
      Row("siri", words.sayIt, detail: words.phrase, end: .nothing(nil)),
      Row("control", words.control, detail: words.addLockNow, end: .nothing(nil)),
      Row("watch", words.watch, detail: words.addOnWatch, end: .nothing(nil)),
      Row("sleeping", words.whenSleepTurnsOn, detail: words.threeSteps),
      Row("charging", words.whenCharging, detail: words.threeSteps),
    ]
    return Page(
      .otherWays, .list, wayOut: .back, title: words.title,
      parts: [.rows(rows), .note(words.sameApps)])
  }

  private static func steps(_ id: PageID, _ title: Phrase, _ steps: [Phrase]) -> Page {
    Page(id, .list, wayOut: .back, title: title, parts: [.steps(steps)])
  }
}
