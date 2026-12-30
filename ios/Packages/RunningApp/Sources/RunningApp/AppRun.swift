import AlarmDevice
import AppIntents
import Diary
import Foundation
import Promises
import SavedFiles
import SavedFilesDevice
import SleepRecordDevice
import Start
import StartDevice
import WidgetRules
import WidgetsDevice

/// What the app does as it starts, before anything is on screen.
@MainActor
public enum AppRun {
  private static var starter: Starter?
  private static var phone: PhoneStart?
  private static var home: PhonePlaces?
  /// The last steps, for the developers' page. Whoever has something to note tells it, and that's all.
  static private(set) var diary: DiaryKeeping?

  public static func report(_ snapshot: Snapshot) async -> String? {
    await diary?.report(snapshot)
  }

  /// The first three are the places watched, from the one object that may watch them. Only the app
  /// loads the lock, so it brings it. `isAhead`, `age` and `first` are how iPhone started the app.
  public static func resume(
    stopPlaces: @escaping @Sendable () async -> Bool,
    placeNames: @escaping @Sendable () async -> [String]?,
    stopNamed: @escaping @Sendable ([String]) async -> Bool, lock: AppLock, asks: LockAsks,
    isOpened: @escaping @Sendable () -> Bool,
    isAhead: Bool, age: TimeInterval?, at first: ContinuousClock.Instant,
    clock: @escaping @Sendable () -> Date
  ) {
    let time = OpeningTime(isAhead: isAhead, age: age, at: first)
    // Made here, so that news of coming home finds someone listening.
    let home = PhonePlaces()
    self.home = home
    home.news = { Task { await matchAlarms(clock) } }
    home.listen()
    // The earlier app's places, and the one the app watches now.
    let places = EraseOnPhone.Places(
      stopAll: {
        await home.stop(home.names())
        return await stopPlaces()
      },
      names: {
        guard let earlier = await placeNames() else { return nil }
        return await earlier + home.names()
      },
      stop: {
        await home.stop($0)
        return await stopNamed($0)
      })
    let diary = DiaryKeeping(clock)
    self.diary = diary
    let notes = diary.diary
    let phone = PhoneStart(places: places, lock: lock, disk: diary.disk) { what, time in
      let (seconds, rest) = time.components
      notes.note(.took(what, Int(seconds * 1000 + rest / 1_000_000_000_000_000)))
    }
    self.phone = phone
    diary.begin(phone.files)
    appParts = AppParts(asks, files: phone.files, diary.diary, places: home, clock: clock)
    health = PhoneSleep(files: phone.files)
    let starter = Starter(phone)
    self.starter = starter
    // One that iPhone started behind has nobody waiting for its page.
    if isOpened() {
      Task { await time.note(in: diary.diary, once: starter, within: pageMayTake) }
    }
    // A widget's button starts the app behind and waits for this.
    WidgetButtons.handle { command, now in await carryOut(command, at: now) }
    taps = NotificationTaps.listen { await tapped($0, clock) }
    // The times iPhone is given are clock times, so they're all decided again.
    for name in [Notification.Name.NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { _ in
        Task { await matchAlarms(clock) }
      }
    }
    Task {
      // Before the parts are read, so that "I'm up" on a ringing alarm waits for nothing.
      await ImUp.listen { await gotUp(at: $0) }
      AlarmStopped.listen { await matchAlarms(clock) }
      await parts()
      // Someone waits for the first page, and the pages read all of this themselves.
      if isOpened() { await starter.pageIsUp(within: pageMayTake) }
      // Whatever woke the app. With a page there, that one's reading does it over.
      await matchAlarms(clock)
    }
  }

  private static let pageMayTake = Duration.seconds(10)

  /// A widget's button, through the same doors as the app's own.
  private static func carryOut(_ command: AppCommand, at now: Date) async -> Tapper.Done {
    let answer = await made(clock: { now })?.carryOut(fromOutside: command)
    diary?.diary.outside(command, answer)
    if let answer { return Tapper.Done(answer: answer, status: answer.status) }
    return Tapper.Done(status: await parts()?.lock?.status(at: now))
  }

  private static var taps: NotificationTaps?
  /// A page a tap asked for before there was anyone to show it.
  private static var asked: PageID?
  /// Set by whoever shows pages.
  static var pageAsked: (() -> Void)?

  static func takeAsked() -> PageID? {
    defer { asked = nil }
    return asked
  }

  /// A tap on a notification or on one of its buttons.
  private static func tapped(
    _ command: AppCommand, _ clock: @escaping @Sendable () -> Date
  ) async {
    guard case .open(let page) = command else {
      let host = made(clock: clock)
      let answer = await host?.carryOut(fromOutside: command)
      diary?.diary.outside(command, answer)
      // A "Yes" that can't be kept leaves the page that says why.
      if let page = host?.toOpen {
        asked = page
        pageAsked?()
      }
      return
    }
    asked = page
    pageAsked?()
  }

  /// iPhone woke the app with no page to show.
  public static func woken(clock: @escaping @Sendable () -> Date) async {
    await made(clock: clock)?.wake()
  }

  /// Work on the saved files that can wait until the first page has been there for a while.
  public static func tidy(at now: Date) async { await phone?.tidy(at: now) }

  /// One of each for the running app, however often the pages are made again.
  private static var appParts: AppParts?
  static private(set) var health: PhoneSleep?
  /// The app's one way to its files, for the developers' page.
  public static var files: (any Filing)? { phone?.files }

  /// What the app's pages run on. Nil before `resume`.
  static func host(clock: @escaping @Sendable () -> Date) -> (AppHost, DeveloperKeeper)? {
    guard let host = made(clock: clock), let parts = appParts else { return nil }
    return (host, parts.developers)
  }

  /// "I'm up", tapped on the alarm. The alarm knows nothing of the lock: this is where they meet.
  private static func gotUp(at now: Date) async {
    let answer = await made(clock: { now })?.carryOut(fromOutside: .lock(.imUp))
    diary?.diary.outside(.lock(.imUp), answer)
  }

  /// The alarms, to where the phone is and what time it is now, with or without a page.
  private static func matchAlarms(_ clock: @escaping @Sendable () -> Date) async {
    await made(clock: clock)?.wake()
  }

  private static func made(clock: @escaping @Sendable () -> Date) -> AppHost? {
    guard let starter, let parts = appParts else { return nil }
    let phone = phone
    return AppHost(
      starter, phone: parts.phone, keepers: parts.keepers, clock: clock,
      calendar: { .autoupdatingCurrent },
      past: { phone?.pastNights(at: $0, in: $1) ?? [] }, sleep: health,
      trouble: phone?.trouble(), later: { BackgroundWake.ask(at: clock()) },
      quiet: .milliseconds(600))
  }

  /// The one set of parts for the screens. Also asked at every return to the front, so that
  /// whatever could not be started the last time is tried again.
  @discardableResult
  public static func parts() async -> Started? { await starter?.start() }

  /// The same delete the screens use. False when something is left.
  public static func deleteEverything(at now: Date) async -> Bool {
    guard let starter else { return false }
    let started = await starter.deleteEverything(at: now, in: .autoupdatingCurrent)
    return !started.couldNotDelete
  }
}

/// The buttons iPhone draws for the app's own parts.
public struct AppRunIntents: AppIntentsPackage {
  public static var includedPackages: [any AppIntentsPackage.Type] { [AlarmIntents.self] }
}
