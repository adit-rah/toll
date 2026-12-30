import Alarm
import Foundation
import Promises
import Synchronization

@testable import LockDevice
@testable import LockRules
@testable import SavedFiles

/// A whole made-up iPhone: its Screen Time, the lock's files, the app's folder and its permissions.
final class SimPhone: ScreenTime, LockDisk, Disk, Sendable {
  let used = WayOutUsed()
  struct State {
    var files: [String: Data] = [:]
    /// Of the lock's files, how often each was written. A real one is a new file each time.
    var writes: [String: Int] = [:]
    var shields: Set<String> = []
    /// What each was last shut with.
    var shutWith: [String: AppChoice] = [:]
    var timers: [String: TimerHours] = [:]
    var allows = true
    /// Takes no new timer, as when there are too many.
    var takesNoTimer = false
    /// Says no to everything iPhone asks.
    var refuses = false
    var takesTimer: @Sendable (String) -> Bool = { _ in true }
    // Behind the doors in `Doors.swift`.
    var slept: [SleepDay] = []
    var askedSleep = false
    var isHome = true
    var placeAccess = PlaceAccess.notAsked
    var alarms: [UUID: HeldAlarm] = [:]
    var refusesAlarms = false
    /// Every notification ever handed to iPhone, by id: when it shows, and its words.
    var sent: [String: (at: Date, words: String)] = [:]
    var isFull = false
    /// iPhone doesn't say what they've allowed.
    var holdsAnswers = false
    var notificationsAllowed: Bool?
    /// The version someone had last opened before the app was started now.
    var openedBefore = "2"
    /// Restarted and not yet unlocked: no file can be read or written.
    var isSealed = false
    /// The same, for the app's own folder only: the lock's files open before that.
    var isFolderSealed = false
    var notifications: [String] = []
    var zone = "America/Toronto"
    /// What its clock says, once someone holds it.
    var clock: Date?
    /// Seconds nobody can change by setting the clock.
    var ticks = 0.0
    /// How often the lock's files were looked at.
    var looks = 0
    /// The disk doesn't answer when this one is read.
    var stuckFile: String?
    /// The app's files that the thread that draws waited for.
    var readByPages: [String] = []
  }
  let state = Mutex(State())
  /// What each call takes, and how many there were.
  let pace = Mutex(Pace())
  let mark = UUID().uuidString
  let folder: URL

  init() {
    folder = FileManager.default.temporaryDirectory.appendingPathComponent(
      "life-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }
  deinit { try? FileManager.default.removeItem(at: folder) }

  var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: state.withLock { $0.zone }) ?? .gmt
    return calendar
  }
  var allows: Bool { state.withLock { $0.allows } }
  var refuses: Bool { state.withLock { $0.refuses } }
  var isSealed: Bool { state.withLock { $0.isSealed } }
  private var isFolderShut: Bool { state.withLock { $0.isSealed || $0.isFolderSealed } }
  var isFull: Bool { state.withLock { $0.isFull } }
  var isShut: Bool { !state.withLock { $0.shields }.isEmpty }
  /// The apps that are shut now.
  var shutApps: [AppChoice] {
    state.withLock { held in held.shields.sorted().compactMap { held.shutWith[$0] } }
  }
  func set(_ edit: (inout State) -> Void) { state.withLock { edit(&$0) } }
  func takeAwayScreenTime() {
    set {
      $0.allows = false
      $0.shields = []
      $0.timers = [:]
    }
  }

  // Screen Time
  func timers() -> [String] {
    takeTime(.screenTime, isQuestion: true)
    return state.withLock { Array($0.timers.keys) }
  }
  func start(_ name: String, _ hours: TimerHours) -> Bool {
    takeTime(.screenTime)
    while pace.withLock({ $0.slowTimer.map(name.hasPrefix) ?? false }) {
      Thread.sleep(forTimeInterval: 0.002)
    }
    return state.withLock {
      guard $0.allows, !$0.takesNoTimer, $0.takesTimer(name) else { return false }
      $0.timers[name] = hours
      return true
    }
  }
  func stop(_ names: [String]) {
    takeTime(.screenTime)
    state.withLock { for name in names { $0.timers[name] = nil } }
  }
  func shut(_ shield: String, _ apps: AppChoice) {
    takeTime(.screenTime)
    heldOneShuts()
    state.withLock {
      guard $0.allows else { return }
      $0.shields.insert(shield)
      $0.shutWith[shield] = apps
    }
  }
  func open(_ shield: String) {
    takeTime(.shield)
    state.withLock { _ = $0.shields.remove(shield) }
    heldOneOpened()
  }
  func isShut(_ shield: String) -> Bool {
    takeTime(.shield, isQuestion: true)
    return state.withLock { $0.shields.contains(shield) }
  }
  func canRead(_ apps: AppChoice) -> Bool { apps.data != nil }

  // The lock's files
  func look(at name: String) -> LockDevice.OnDisk {
    state.withLock {
      $0.looks += 1
      return $0.isSealed ? .shut : $0.files[name].map(LockDevice.OnDisk.data) ?? .nothing
    }
  }
  func put(_ data: Data, at name: String) -> Bool {
    takeTime(.lockSave)
    return state.withLock {
      guard !$0.isFull, !$0.isSealed else { return false }
      $0.files[name] = data
      $0.writes[name, default: 0] += 1
      return true
    }
  }
  func remove(_ name: String) { state.withLock { $0.files[name] = nil } }
  func move(_ name: String, to other: String) -> Bool {
    state.withLock {
      guard let data = $0.files[name] else { return false }
      $0.files[other] = data
      $0.writes[other, default: 0] += 1
      $0.files[name] = nil
      return true
    }
  }
  func stamp(of name: String) -> Stamp {
    state.withLock { state in state.files[name] == nil ? .none : .file([state.writes[name] ?? 0]) }
  }
  func hasEarlierLock() -> Bool { false }
  /// The same lock files and shields on a second iPhone, for asking what would happen.
  func copied() -> SimPhone {
    let copy = SimPhone()
    let now = state.withLock { $0 }
    copy.state.withLock { $0 = now }
    return copy
  }

  /// On Linux the main queue has no thread of its own.
  private static let drawing: DispatchSpecificKey<Bool> = {
    let key = DispatchSpecificKey<Bool>()
    DispatchQueue.main.setSpecific(key: key, value: true)
    return key
  }()
  private static var isWhereItDraws: Bool { DispatchQueue.getSpecific(key: drawing) == true }

  // The app's folder
  private let disk = PhoneDisk()
  func look(at url: URL) -> SavedFiles.OnDisk {
    if Self.isWhereItDraws { set { $0.readByPages.append(url.lastPathComponent) } }
    while state.withLock({ $0.stuckFile == url.lastPathComponent }) {
      Thread.sleep(forTimeInterval: 0.005)
    }
    let found = disk.look(at: url)
    return isFolderShut && found != .nothing ? .shut : found
  }
  func put(_ data: Data, at url: URL, opens: Saved.Opens, inBackup: Bool) throws {
    takeTime(.save)
    if isFull || isFolderShut { throw CocoaError(.fileWriteOutOfSpace) }
    try disk.put(data, at: url, opens: opens, inBackup: inBackup)
  }
  func move(_ url: URL, over other: URL) throws {
    if isFolderShut { throw CocoaError(.fileWriteNoPermission) }
    try disk.move(url, over: other)
  }
  func copy(_ url: URL, to other: URL) throws {
    if isFull { throw CocoaError(.fileWriteOutOfSpace) }
    try disk.copy(url, to: other)
  }
  func changed(_ url: URL) -> Date? { disk.changed(url) }
  func remove(_ url: URL) throws {
    if isFolderShut { throw CocoaError(.fileWriteNoPermission) }
    try disk.remove(url)
  }
  func names(in folder: URL) -> [String]? { disk.names(in: folder) }
  func keepOutOfBackup(_ url: URL) throws {}
  func make(folder: URL) throws { try disk.make(folder: folder) }
  func hold(_ url: URL, _ body: () -> Void) -> Bool { disk.hold(url, body) }

  /// The next time iPhone calls about a timer, after `from`.
  func nextCall(after from: Date) -> (at: Date, name: String, isStart: Bool)? {
    let calendar = calendar
    var best: (at: Date, name: String, isStart: Bool)?
    for (name, hours) in state.withLock({ $0.timers }) {
      func when(_ parts: DateComponents) -> Date? {
        if !hours.repeats {
          var gregorian = Calendar(identifier: .gregorian)
          gregorian.timeZone = calendar.timeZone
          return gregorian.date(from: parts).flatMap { $0 > from ? $0 : nil }
        }
        return calendar.nextDate(after: from, matching: parts, matchingPolicy: .nextTime)
      }
      var calls = [(when(hours.start), true), (when(hours.end), false)]
      if let warning = hours.warning, let end = when(hours.end) {
        let at = end.addingTimeInterval(-Double(warning) * 60)
        calls.append((at > from ? at : nil, false))
      }
      for case (let at?, let isStart) in calls where at < (best?.at ?? .distantFuture) {
        best = (at, name, isStart)
      }
    }
    return best
  }
}

extension TimerHours {
  init(start: DateComponents, end: DateComponents, repeats: Bool) {
    self.init(
      LockTimer(name: "-", hours: .daily(from: .init(0, 0), to: .init(1, 0))), in: Calendar.current)
    self.start = start
    self.end = end
    self.repeats = repeats
  }
}

extension SimPhone {
  /// A new iPhone set up from this one's backup: that one file, and no apps chosen.
  func restored() -> SimPhone {
    let new = SimPhone()
    try? FileManager.default.copyItem(
      at: folder.appendingPathComponent("settings.json"),
      to: new.folder.appendingPathComponent("settings.json"))
    return new
  }
}
