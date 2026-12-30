#if os(iOS)
  import EarlierFiles
  import Foundation
  import FriendsDevice
  import Keeping
  import Messages
  import MessagesDevice
  import OpeningOnPhone
  import PlanEngine
  import PlanEngineDevice
  import PostOffice
  import PostOfficeDevice
  import Promises
  import SavedFiles
  import SavedFilesDevice
  import Start
  import Synchronization

  extension Starter {
    /// With this moment and the phone's own calendar.
    public func start() async -> Started {
      await start(at: Date(), in: .autoupdatingCurrent)
    }
  }

  /// The real parts on this iPhone. It decides nothing: `Starter` has the order.
  public final class PhoneStart: StartingPhone {
    /// What the parts handed out now write through.
    private let gates: Gates
    /// How whoever keeps something for the pages gets to the disk. Nobody waits for it.
    public var files: any Filing { saved }
    private let saved: BehindFiles
    private let behind = Behind()
    private let allNights = Mutex<AllNights?>(nil)
    private let folders: Folders?
    private let places: EraseOnPhone.Places

    private let appLock: AppLock
    /// Nil until there's a place to send to.
    private let office: FriendsOffice?
    private let tidying: Mutex<Upkeep?>
    private let hearsTimes: @Sendable (StaticString, Duration) -> Void

    /// `disk` is this iPhone's own, or one around it that notes how each file goes.
    public init(
      places: EraseOnPhone.Places, lock: AppLock, disk: any Disk = PhoneDisk(),
      took: @escaping @Sendable (StaticString, Duration) -> Void = { _, _ in }
    ) {
      hearsTimes = took
      appLock = lock
      let folders = Folders.onPhone(isApp: true)
      self.folders = folders
      let gates = Gates(disk: disk) { DeleteEverything.isUnfinished(in: folders?.shared) }
      self.gates = gates
      saved = BehindFiles(gates.files, behind) { gates.now.waiting.door }
      self.places = places
      office = PostPlace.now.map {
        FriendsOffice(
          wire: URLSessionWire(base: $0.office), keys: KeychainSafe(group: nil, synced: true),
          own: KeychainSafe(group: nil, synced: false), links: $0.links)
      }
      CrashNotes.listen()
      tidying = Mutex(nil)
      let files: any Filing = saved
      tidying.withLock { $0 = folders.flatMap { .onPhone($0, files: files, lock: lock) } }
    }

    /// What can wait, once the first page has been there for a while. Called again it does nothing until
    /// the next day.
    public func tidy(at now: Date) async {
      guard let upkeep = tidying.withLock({ $0 }) else { return }
      await BitLonger.during(
        "upkeep", { await upkeep.run(at: now) }, whenOver: { await upkeep.pause() })
    }

    public func took(_ what: StaticString, _ time: Duration) { hearsTimes(what, time) }

    public func readAgain() async { folders?.tryAgain() }

    public func prepareFolders() async -> Bool { folders?.prepare() ?? false }

    public func finishDeletion(at now: Date) async -> EraseResult? {
      // Shorter than the first page waits for a start.
      await gates.deleting { await deletion(at: now, askingFor: .seconds(2))?.goOn(at: now) }
    }

    public func deleteEverything(at now: Date) async -> EraseResult? {
      // The rest may wait on the network, and names shouldn't stand on the Home Screen meanwhile.
      if let shelf = folders.map({ FriendsWidgetFile(kept: $0.kept, files: PlainFiles()) }) {
        _ = shelf.clear()
        shelf.drawAgain()
      }
      // One that's still being finished may take its time. Apps don't wait for it.
      return await gates.deleting(atOnce: openShieldsAndLock) {
        await deletion(at: now, askingFor: .seconds(8))?.start(at: now)
      }
    }

    public func deletionRead(at now: Date) async {
      await deletion(at: now, askingFor: .zero)?.understood()
    }

    /// Nobody waits longer than `time` for the server to say that a box is closed. One it hasn't
    /// answered for is asked about at the next launch.
    private func deletion(at now: Date, askingFor time: Duration) -> DeleteEverything? {
      guard let folders else { return nil }
      let appLock = appLock
      // Without a post office there can be no box.
      let box = office.map { office in
        EraseOnPhone.Box(
          delete: { await office.deleteBoxes(within: time) },
          goOn: { await office.goOnClosing(within: time) })
      }
      let phone = EraseOnPhone(
        folders: folders,
        lock: { await appLock.forget(at: now) }, places: places, box: box)
      return DeleteEverything(phone: phone, shared: folders.shared)
    }

    public func openEverything() async { openShieldsAndLock() }

    private func openShieldsAndLock() {
      appLock.openAll()
      EraseOnPhone.openShields()
    }

    public func openAnyway(_ way: LockCommand, at now: Date, in calendar: Calendar) async -> Date? {
      // A timer left behind by a deletion would be all there is of a lock.
      guard !gates.isKnownShut else {
        await openEverything()
        return nil
      }
      // What the earlier version locked apps with is the start's to open.
      EraseOnPhone.openShields()
      return await appLock.openAnyway(way, at: now, in: calendar)
    }

    public func isFromLockedMenu(at now: Date) async -> Bool {
      await appLock.isFromLockedMenu(at: now)
    }

    public func letGo() async {
      allNights.withLock { $0 = nil }
      // First, so that no job puts back something that's being deleted.
      await tidying.withLock { $0 }?.stop()
      gates.shut()
      office?.letGo()
    }

    public func settings() async -> SettingsCopy? {
      folders.flatMap { SettingsFile(shared: $0.shared, files: files) }?.read()
    }

    public func keepJustTheLock(_ on: Bool) async {
      folders.flatMap { SettingsFile(shared: $0.shared, files: files) }?.keep(justTheLock: on)
    }

    public func keepSettings(of lock: any LockPart) async {
      let mine = Keychain().mark.current(new: UUID().uuidString)
      folders.flatMap { SettingsFile(shared: $0.shared, files: files) }?.keep(
        SettingsCopy(
          usual: lock.usual(), rules: lock.rules(), daytime: lock.daytime(), phone: mine))
    }

    public func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {
      guard let folders else { return }
      NightsFile(kept: folders.kept, files: files)?.fill(
        from: lock.nights(),
        earlier: {
          Keychain().earlierNights().flatMap {
            EarlierFolder(shared: folders.shared).nights(copies: $0, in: calendar)
          }
        }, at: now, in: calendar,
        then: { all in allNights.withLock { $0 = all } })
    }

    /// The nights pages look back over. Every page asks, on the main thread, so it's what `keepNights`
    /// last had of the file and never a reading of it.
    public func pastNights(at now: Date, in calendar: Calendar) -> [PastNight] {
      allNights.withLock { $0 }?.past(84, at: now, in: calendar) ?? []
    }

    private var lost: (any Storing<Bool>)? {
      folders.flatMap { files.open(.startNote, in: $0.shared, format: Format<Bool>()) }
    }

    public func isLost() async -> Bool { lost?.read().value ?? false }

    public func setLost(_ isLost: Bool) async {
      guard isLost else {
        lost?.delete()
        return
      }
      lost?.write(true)
    }

    public func readEarlierNights(in calendar: Calendar) async -> [NightRecord]? {
      guard let folders else { return nil }
      let copies = Keychain().earlierNights()
      return EarlierFolder(shared: folders.shared).nights(copies: copies, in: calendar)
    }

    public func lock() async -> LockSeat? {
      .real(appLock.make(Keychain().mark.current(new: UUID().uuidString)))
    }

    public func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
      guard let folders else { return .shut }
      // The copies are part of telling whether it was ever here, and are not waited for.
      let copies = Keychain().earlierNights()
      let found = EarlierFolder(shared: folders.shared).read(copies: copies, in: calendar)
      guard case .app(let app, let wasEnded) = found, EarlierOnPhone.needsAppsAgain() else {
        return found
      }
      return .app(app.forgettingApps(), wasEnded: wasEnded)
    }

    /// Through the one object that watches them: a second watcher would not be safe.
    public func stopEarlierPlaces() async { _ = await places.stopAll() }

    public func clearEarlier() async { await EarlierOnPhone.takeDownTheRest() }

    public func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
      guard keeps else { return StandIn.plan() }
      let gate = gates.now
      return folders.flatMap {
        GatedPlan(kept: $0.kept, gate: gate, disk: gates.disk, files: saved)
      }.map {
        Planner(store: $0, lock: lock, calendar: { Calendar.autoupdatingCurrent })
      }
    }

    public func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
      guard keeps else { return StandIn.messages() }
      // Taken before the read, so that a part let go during a slow one can't write.
      let gate = gates.now
      guard let folders,
        let store = KeptFiles(disk: gates.disk, { gate.waiting }).open(
          .messages, in: folders.kept, format: .messages, join: .messages),
        let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
      else { return nil }
      let history: History
      switch store.read() {
      case .value(let kept), .part(let kept, _): history = kept
      case .nothing: history = History()
      // Whatever they'd asked not to hear is in there somewhere.
      case .unreadable: history = .lost
      // Starting empty would say again what was already said, or what they asked not to hear.
      case .shut, .newer: return nil
      }
      let behind = saved.behind(.messages, in: folders.kept, store)
      let messenger = Messenger(
        appName: appName, plan: plan, history: history,
        calendar: { Calendar.autoupdatingCurrent }, save: { if gate.isOpen { behind.write($0) } })
      return MessageParts(
        messages: messenger,
        outbox: Postbox(messenger, centre: GatedCentre(centre: PhoneNotifications(), gate: gate)))
    }

    /// What's wrong with the app itself, for the pages. It asks whichever parts are in just then.
    public func trouble() -> any TroublePart {
      let about = AboutPhone.here
      return TroubleDesk(
        folders: folders, unsaved: { [self] in gates.now.waiting.unsaved() },
        lost: { [self] in gates.now.waiting.lost() },
        crashes: { CrashNotes.newest() }, about: (about.app, about.iOS, about.kind),
        door: { [self] in gates.now.waiting.door }, disk: gates.disk)
    }

    public func saveWhatWaits() async {
      gates.now.waiting.tryAgain()
      saved.tryAgain()
    }

    public func readFilesAhead() { saved.readAhead() }

    public func settled() async { await behind.settled() }

    public func holdAnswers() { behind.hold(BehindFiles.answers) }
    public func letAnswersGo() { behind.letGo(BehindFiles.answers) }

    public func whenUnsaved(_ hear: @escaping @Sendable () -> Void) { behind.whenUnsaved(hear) }

    /// Straight to the disk: it's there before the lock is asked.
    public var asked: (any Storing<LockAsked>)? {
      folders.flatMap { gates.files.open(.lockAsked, in: $0.kept, format: Format()) }
    }
    public var said: (any Storing<PhoneSaid>)? {
      folders.flatMap {
        gates.files.open(.phoneSaid, in: $0.kept, format: Format(new: PhoneSaid()))
      }
    }
    public var openedBefore: String? { ThisOpening.watch.before }
    public var openedLast: String? { ThisOpening.watch.last }

    public func friends() async -> FriendParts? {
      guard let office else { return NoFriendsYet.parts }
      // Taken before the list is read, so that a part let go meanwhile can't write.
      let gate = gates.now
      guard let folders else { return nil }
      return office.parts(
        kept: folders.kept, files: KeptFiles { gate.waiting }, door: gate.waiting.door)
    }
  }
#endif
