import EarlierFiles
import Foundation
import Promises
import StandIns
import Synchronization

@testable import SavedFiles
@testable import Start

/// What stays on the phone between launches, and what goes wrong on it.
struct Phone: Equatable, Sendable {
  // What's there.
  var isEarlier = true
  var erasing: [Erased] = []
  /// Nil until the new lock has begun.
  var began: Beginning?
  var oldReminders = true
  var oldPlaces = true

  // What goes wrong.
  var covers = true
  var boxGoes = true
  var filesGo = true
  var seat = Seat.real
  var earlier = Read.app
  /// Where the earlier app's real files are, read in place of `earlier`.
  var earlierFiles: URL?
  var saves = true
  var hasPlan = true
  /// What plan.json holds. Nobody has set one up unless a test says so.
  var planFile = PlanFile.nothing
  var hasMessages = true
  var hasFriends = true
  /// How late these two answer.
  /// The plan isn't read until this is opened.
  var planWaits: Gate?
  /// The earlier app isn't cleared away until this is opened.
  var clearWaits: Gate?
  var friendsTakes = Duration.zero
  /// Friends aren't read until this is opened.
  var friendsWaits: Gate?
  /// What they chose about "just the lock", and the file it's kept in doesn't take it until opened.
  var choice: Bool?
  var choiceWaits: Gate?
  var settingsTake = Duration.zero
  /// The lock's files are gone and iPhone still has its timers, so it isn't new.
  var lostItsFiles = false
  /// What came with a backup.
  var backup: SettingsCopy?
  var restored: UsualHours?
  var lost = false
  var nights: [NightRecord] = []
  var broughtNights: [NightRecord]?
  /// Nothing more can be written.
  var isFull = false
  /// Whether iPhone takes the timer that locks apps again, and when it says so.
  var takesTimers = true
  var wayOutWaits: Gate?

  enum Seat { case real, standIn, none }
  enum PlanFile { case nothing, aPlan, unreadable }
  enum Read { case app, unfinished, shut, lost, nothing }
}

/// A phone that can die: after `steps` changes nothing more reaches it.
final class PretendStart: StartingPhone {
  private struct State {
    var phone: Phone
    var steps: Int
    var asked: [String] = []
  }
  private let state: Mutex<State>

  /// What stands in for the lock, when a test brings its own.
  private let standingIn: (any LockPart)?

  /// The lock a test brings in place of the pretend one, and what deleting and opening tell it.
  private let real: (any StartingLock)?
  private let onDelete: (@Sendable (Date) async -> Void)?
  private let onOpenEverything: (@Sendable () -> Void)?
  private let atDeletion = Mutex([String]())
  private let heard = Mutex([PlanCommand]())
  /// The app was opened from the menu on a locked app.
  let isFromMenu = Mutex(false)
  /// The messages a test brings in place of the pretend ones.
  private let messenger: (any MessagePart)?
  private let sender: (any Outbox)?

  /// Patient, unless the test brought something that may be slow or never answer.
  var startWaits: StartWaits {
    let phone = phone
    let isBrought =
      standingIn != nil || real != nil || onDelete != nil || onOpenEverything != nil
      || messenger != nil || sender != nil
    let isHeld =
      phone.planWaits != nil || phone.choiceWaits != nil || phone.clearWaits != nil
      || phone.friendsWaits != nil
      || phone.wayOutWaits != nil
      || phone.friendsTakes != .zero
      || phone.settingsTake != .zero
    return isBrought || isHeld ? .app : StartWaits(part: .seconds(600), lock: .seconds(600))
  }

  /// What the brought lock had begun by the time anything was erased.
  var begunWhenDeleted: [String] { atDeletion.withLock { $0 } }

  init(
    _ phone: Phone = Phone(), dyingAfter steps: Int = .max, standingIn: (any LockPart)? = nil,
    real: (any StartingLock)? = nil, onDelete: (@Sendable (Date) async -> Void)? = nil,
    onOpenEverything: (@Sendable () -> Void)? = nil, messages: (any MessagePart)? = nil,
    outbox: (any Outbox)? = nil
  ) {
    messenger = messages
    sender = outbox
    self.standingIn = standingIn
    self.real = real
    self.onDelete = onDelete
    self.onOpenEverything = onOpenEverything
    state = Mutex(State(phone: phone, steps: steps))
  }

  func isFromLockedMenu(at now: Date) async -> Bool {
    isFromMenu.withLock { isFrom in
      defer { isFrom = false }
      return isFrom
    }
  }

  var phone: Phone { state.withLock { $0.phone } }
  /// Every command that reached the plan.
  var planHeard: [PlanCommand] { heard.withLock { $0 } }
  var asked: [String] { state.withLock { $0.asked } }
  var looks: Int { asked.filter { $0.hasPrefix("look") }.count }

  fileprivate func ask(_ what: String) -> Phone {
    state.withLock {
      $0.asked.append(what)
      return $0.phone
    }
  }

  fileprivate func change(_ edit: (inout Phone) -> Void) {
    state.withLock {
      guard $0.steps > 0 else { return }
      $0.steps -= 1
      edit(&$0.phone)
    }
  }

  func prepareFolders() async -> Bool { ask("folders").covers }

  func finishDeletion(at now: Date) async -> EraseResult? {
    let phone = ask("deletion")
    guard !phone.erasing.isEmpty else { return nil }
    var left: [Erased] = []
    if !phone.boxGoes, phone.erasing.contains(.box) { left.append(.box) }
    if !phone.filesGo, phone.erasing.contains(.files) { left.append(.files) }
    change { $0.erasing = left }
    return EraseResult(left: left, isNoteSafe: true)
  }

  func deleteEverything(at now: Date) async -> EraseResult? {
    _ = ask("delete")
    if let lock = real as? MadeLock { atDeletion.withLock { $0 = lock.begins } }
    await onDelete?(now)
    change { $0.erasing = Erased.allCases }
    return await finishDeletion(at: now)
  }

  func readAgain() async { _ = ask("read again") }

  func deletionRead(at now: Date) async { _ = ask("deletion read") }
  func letGo() async { _ = ask("let go") }
  /// Only a phone with a backup is noted, so the order of the others reads as their steps.
  func settings() async -> SettingsCopy? {
    try? await Task.sleep(for: phone.settingsTake)
    return phone.backup == nil ? nil : ask("settings").backup
  }
  func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {
    _ = ask("all nights")
  }

  func openEverything() async {
    _ = ask("open everything")
    onOpenEverything?()
  }

  func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async -> Date? {
    let phone = ask("open anyway")
    await phone.wayOutWaits?.wait()
    return phone.takesTimers ? now + 300 : nil
  }

  func keepSettings(of lock: any LockPart) async { _ = ask("keep") }
  func isLost() async -> Bool { phone.lost }
  func saveWhatWaits() async { ask("save again") }
  func setLost(_ isLost: Bool) async { change { if !$0.isFull { $0.lost = isLost } } }
  func readEarlierNights(in calendar: Calendar) async -> [NightRecord]? {
    let phone = ask("nights")
    guard let files = phone.earlierFiles else { return phone.nights }
    return EarlierFolder(shared: files).nights(copies: [], in: calendar)
  }

  func lock() async -> LockSeat? {
    switch ask("lock").seat {
    case .real: .real(real ?? PretendLock(self))
    case .standIn: .standIn(standingIn ?? StandInLock(People.losesTrack))
    case .none: nil
    }
  }

  func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
    let phone = ask("read")
    guard phone.isEarlier else { return .nothing }
    if let files = phone.earlierFiles {
      return EarlierFolder(shared: files).read(copies: [], in: calendar)
    }
    return switch phone.earlier {
    case .app: .app(Self.earlierApp(isSetUp: true), wasEnded: false)
    case .unfinished: .app(Self.earlierApp(isSetUp: false), wasEnded: false)
    case .shut: .shut
    case .lost: .lost(wasEnded: false)
    case .nothing: .nothing
    }
  }

  func stopEarlierPlaces() async {
    _ = ask("places")
    change { $0.oldPlaces = false }
  }

  let timed = Mutex<Set<String>>([])
  func took(_ what: StaticString, _ time: Duration) { _ = timed.withLock { $0.insert("\(what)") } }

  func keepJustTheLock(_ on: Bool) async {
    await phone.choiceWaits?.wait()
    _ = ask("choice")
  }

  func clearEarlier() async {
    await phone.clearWaits?.wait()
    _ = ask("clear")
    change { $0.oldReminders = false }
  }

  func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
    await phone.planWaits?.wait()
    let phone = ask(keeps ? "plan" : "made-up plan")
    guard phone.hasPlan else { return nil }
    return PretendPlan(file: phone.planFile, choice: phone.choice) { command in
      self.heard.withLock { $0.append(command) }
    }
  }

  func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
    ask(keeps ? "messages" : "made-up messages").hasMessages
      ? MessageParts(messages: messenger ?? StandInMessages(), outbox: sender ?? StandInOutbox())
      : nil
  }

  func friends() async -> FriendParts? {
    try? await Task.sleep(for: phone.friendsTakes)
    await phone.friendsWaits?.wait()
    guard ask("friends").hasFriends else { return nil }
    let office = StandInPostOffice()
    return FriendParts(
      friends: StandInFriendsPart(), letters: StandInLetters(office), post: StandInPost(office))
  }

  static func earlierApp(isSetUp: Bool) -> EarlierApp {
    let night = """
      {"id":"sleep","kind":"sleep","name":"Sleep","isOn":true,"apps":"AQ==","appCount":4,
      "categoryCount":0,"schedule":{"rules":[{"days":[1,2,3,4,5,6,7],
      "window":{"start":"22:30","end":"07:00"}}]}}
      """
    let finished = isSetUp ? #""setupFinishedAt":"2026-11-02T00:00:00Z","# : ""
    let file = #"{"version":2,\#(finished)"blocks":[\#(night)]}"#
    guard case .app(let app) = EarlierReading(Data(file.utf8)) else {
      preconditionFailure("the sample can't be read")
    }
    return app
  }
}

/// A lock that keeps what it began with on the pretend phone.
struct PretendLock: StartingLock {
  private let phone: PretendStart
  private let rest = StandInLock(People.losesTrack)

  init(_ phone: PretendStart) { self.phone = phone }

  var isFirstTime: Bool { phone.phone.began == nil && !phone.phone.lostItsFiles }

  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    guard phone.phone.saves, !phone.phone.isFull else { return }
    phone.change {
      $0.began = start
      $0.broughtNights = nights
    }
  }

  func whenChanged(_ hears: @escaping @Sendable () -> Void) {}
  func look(at now: Date) async { _ = phone.ask("look \(Int(now.timeIntervalSince1970))") }

  func status(at now: Date) -> LockStatus { rest.status(at: now) }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { rest.would(command, at: now) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    if case .setUsual(let hours) = command { phone.change { $0.restored = hours } }
    return await rest.send(command, at: now)
  }
  func nights() -> [NightRecord] { rest.nights() }
  func usual() -> UsualHours? {
    let phone = phone.phone
    if let restored = phone.restored { return restored }
    switch phone.began {
    case .earlier(let handOver): return handOver.chosen.usual
    case .backup(let copy): return copy.usual
    case .nothing, nil: return nil
    }
  }
  func rules() -> NightRules { rest.rules() }
  func daytime() -> [DaytimeLock] { rest.daytime() }
  func places() -> [SavedPlace] { rest.places() }
}

/// The stand-in, over a file that may hold nothing or not open.
struct PretendPlan: PlanPart {
  let file: Phone.PlanFile
  private let made = StandInPlan(People.losesTrack)

  private let hears: @Sendable (PlanCommand) -> Void

  private let choice: Bool?

  init(
    file: Phone.PlanFile, choice: Bool? = nil,
    hears: @escaping @Sendable (PlanCommand) -> Void = { _ in }
  ) {
    (self.file, self.choice, self.hears) = (file, choice, hears)
  }

  func justTheLockChoice() -> Bool? { choice }

  func canRead() -> Bool { file != .unreadable }
  func plan(at now: Date) -> Plan? { file == .aPlan ? made.plan(at: now) : nil }
  func tonight(_ night: Night) -> Tonight? { file == .aPlan ? made.tonight(night) : nil }
  func offer(at now: Date) -> PlanOffer? { nil }
  func holdingStill(at now: Date) -> HoldingStill? { nil }
  func situation(at now: Date) -> Situation { [] }
  func history() -> [PlanEvent] { [] }
  func send(_ command: PlanCommand, at now: Date) async -> PlanAnswer {
    hears(command)
    return await made.send(command, at: now)
  }
  func questions(at now: Date) -> [PlanQuestion] { [] }
  func facts(at now: Date) -> Facts { Facts() }
  func healthAnswer() -> HealthAnswer { made.healthAnswer() }
  func words(for offer: PlanOffer, name: String, at now: Date) -> OfferWords {
    made.words(for: offer, name: name, at: now)
  }
  func opensCurtains() -> Bool { false }
  func read(nights: [SleepDay], at now: Date) {}
  func calendarTimes(lastEnd: Date?, firstStart: Date?, at now: Date) {}
  func settle(at now: Date) async {}
}
