import Pages
import Promises

/// The 8 ways to move between screens, and no others.
public enum Movement: Sendable, Equatable, CaseIterable {
  case iPhonesOwn, set, rise, open, dim, push, tilt, step

  public var seconds: Double {
    switch self {
    case .iPhonesOwn: 0
    // The page is the new one at once. The window goes on playing the light for longer.
    case .set, .rise: StageNumbers.tilt
    case .open: StageNumbers.open
    case .dim: StageNumbers.dim
    case .push: StageNumbers.push
    case .tilt: StageNumbers.tilt
    case .step: StageNumbers.step
    }
  }
}

/// Why the page is changing, beyond what the two pages say.
public struct MoveCause: Sendable, Equatable {
  public var iPhoneDraws = false
  public var lockHappened = false
  public var firstLookThisMorning = false
  public var fromOutside = false
  /// The tab whose stack both pages are in.
  public var tab: Page.Tab?

  /// The lock turned, or its night is over. That has a movement of its own, whatever else turns the
  /// page with it.
  public var isTheLock: Bool { lockHappened || firstLookThisMorning }

  public init(
    iPhoneDraws: Bool = false, lockHappened: Bool = false, firstLookThisMorning: Bool = false,
    fromOutside: Bool = false, tab: Page.Tab? = nil
  ) {
    self.iPhoneDraws = iPhoneDraws
    self.lockHappened = lockHappened
    self.firstLookThisMorning = firstLookThisMorning
    self.fromOutside = fromOutside
    self.tab = tab
  }

  /// What the lock has done between two looks at how things stand.
  public init(from before: Snapshot, to now: Snapshot, tab: Page.Tab? = nil) {
    self.init(
      lockHappened: !before.lock.isLocked && !before.lock.isNight && now.lock.isLocked,
      firstLookThisMorning: before.lock.isNight && !now.lock.isNight, tab: tab)
  }
}

public struct Motion: Sendable, Equatable {
  public enum Shape: Sendable, Equatable {
    /// iPhone draws it.
    case system
    /// The new picture and ground are there at once, under the old ones as they fade. The words change
    /// with them.
    case tilt
    /// The words fade out, then in, over a picture that stays.
    case step
    case set, rise, push, dim, open
    /// All of it fades: the old words out, then the new ones in.
    case fade
  }
  public let shape: Shape
  public let seconds: Double

  /// How long the old words take to go. The new ones have the rest, so the words of two pages are never
  /// seen over each other. 0 where they pass side by side, or iPhone draws it.
  public var wordsLeave: Double {
    switch shape {
    case .step, .tilt, .fade, .dim, .set, .rise, .open: seconds * StageNumbers.wordsLeave
    case .system, .push: 0
    }
  }
}

public struct MoveSettings: Sendable, Equatable {
  public var reduceMotion = false
  public var lowPower = false
  public var afterLock = false

  public init(reduceMotion: Bool = false, lowPower: Bool = false, afterLock: Bool = false) {
    self.reduceMotion = reduceMotion
    self.lowPower = lowPower
    self.afterLock = afterLock
  }

  /// Whether what moves on a page that stays is seen to slide. Otherwise it fades.
  public var slides: Bool { !reduceMotion && !lowPower && !afterLock }
}

extension Movement {
  /// The one ordered rule. No screen chooses its own.
  public static func between(_ from: Page, _ to: Page, _ cause: MoveCause) -> Movement {
    if cause.iPhoneDraws { return .iPhonesOwn }
    if cause.lockHappened { return .set }
    if cause.firstLookThisMorning { return .rise }
    if cause.fromOutside { return .open }
    if from.light == .awakeAtNight || to.light == .awakeAtNight { return .dim }
    let lists: [Page.Tab] = [.sleep, .friends, .settings]
    if from.layout == .list, to.layout == .list, cause.tab.map(lists.contains) == true {
      return .push
    }
    return from.layout == to.layout ? .step : .tilt
  }

  /// A tap can leave a page's name and change what it is, such as a nap once it's started. It
  /// opens at its top. A new name is a new page already. A number in it may change.
  public static func startsOver(_ from: Page, _ to: Page) -> Bool {
    from.id == to.id && from.title?.letters != to.title?.letters
  }

  /// What's really shown. With Reduce Motion every movement is a fade. After the lock and in Low Power
  /// Mode nothing slides.
  public func motion(_ settings: MoveSettings) -> Motion {
    if self == .iPhonesOwn { return Motion(shape: .system, seconds: 0) }
    let fade = Motion(shape: .fade, seconds: StageNumbers.fade)
    if settings.reduceMotion { return fade }
    let slides = [.push, .tilt, .open, .rise].contains(self)
    if slides, settings.afterLock || settings.lowPower { return fade }
    let shape: Motion.Shape =
      switch self {
      case .iPhonesOwn: .system
      case .set: .set
      case .rise: .rise
      case .open: .open
      case .dim: .dim
      case .push: .push
      case .tilt: .tilt
      case .step: .step
      }
    return Motion(shape: shape, seconds: seconds)
  }
}
