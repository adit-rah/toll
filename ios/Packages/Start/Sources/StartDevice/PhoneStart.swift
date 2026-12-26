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
    private let gate = Mutex(Gate())
    private let allNights = Mutex<AllNights?>(nil)
    private let folders: Folders?
    private let places: EraseOnPhone.Places

    private let appLock: AppLock
    private let tidying: Mutex<Upkeep?>

    public init(places: EraseOnPhone.Places, lock: AppLock) {
      appLock = lock
      folders = Folders.onPhone(isApp: true)
      self.places = places
      CrashNotes.listen()
      tidying = Mutex(folders.flatMap { .onPhone($0, lock: lock) })
    }

    /// What can wait, once the first page has been there for a while. Called again it does nothing until
    /// the next day.
    public func tidy(at now: Date) async {
      guard let upkeep = tidying.withLock({ $0 }) else { return }
      await BitLonger.during({ await upkeep.run(at: now) }, whenOver: { await upkeep.pause() })
    }

    public func readAgain() async { folders?.tryAgain() }

    public func prepareFolders() async -> Bool { folders?.prepare() ?? false }

    public func finishDeletion(at now: Date) async -> EraseResult? {
      await deletion(at: now)?.goOn(at: now)
    }

    public func deleteEverything(at now: Date) async -> EraseResult? {
      // The rest may wait on the network, and names shouldn't stand on the Home Screen meanwhile.
      if let shelf = folders.map({ FriendsWidgetFile(kept: $0.kept) }) {
        _ = shelf.clear()
        shelf.drawAgain()
      }
      return await deletion(at: now)?.start(at: now)
    }

    public func deletionRead(at now: Date) async { await deletion(at: now)?.understood() }

    private func deletion(at now: Date) -> DeleteEverything? {
      guard let folders else { return nil }
      // No box can exist while the post office stands in. A real one must be given to this with a
      // time limit, because a launch doesn't wait on the network.
      let appLock = appLock
      let phone = EraseOnPhone(
        folders: folders,
        lock: { await appLock.forget(at: now) }, places: places, box: nil)
      return DeleteEverything(phone: phone, shared: folders.shared)
    }

    public func openEverything() async {
      appLock.openAll()
      EraseOnPhone.openShields()
    }

    public func letGo() async {
      allNights.withLock { $0 = nil }
      // First, so that no job puts back something that's being deleted.
      await tidying.withLock { $0 }?.stop()
      gate.withLock {
        $0.shut()
        $0 = Gate()
      }
    }

    public func settings() async -> SettingsCopy? {
      folders.flatMap { SettingsFile(shared: $0.shared) }?.read()
    }

    public func keepSettings(of lock: any LockPart) async {
      let mine = Keychain().mark.current(new: UUID().uuidString)
      folders.flatMap { SettingsFile(shared: $0.shared) }?.keep(
        SettingsCopy(
          usual: lock.usual(), rules: lock.rules(), daytime: lock.daytime(), phone: mine))
    }

    public func keepNights(of lock: any LockPart, at now: Date, in calendar: Calendar) async {
      guard let folders else { return }
      NightsFile(kept: folders.kept)?.fill(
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

    private var lost: SavedStore<Bool>? {
      folders.flatMap { SavedStore<Bool>(.startNote, in: $0.shared) }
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
      let gate = gate.withLock { $0 }
      return folders.flatMap { GatedPlan(kept: $0.kept, gate: gate) }.map {
        Planner(store: $0, lock: lock, calendar: { Calendar.autoupdatingCurrent })
      }
    }

    public func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
      guard keeps else { return StandIn.messages() }
      // Taken before the read, so that a part let go during a slow one can't write.
      let gate = gate.withLock { $0 }
      guard let folders,
        let file = SavedStore(.messages, in: folders.kept, format: Format<History>.messages),
        let beside = SavedStore<WaitingSave>(.waitingMessages, in: folders.kept),
        let store = gate.waiting.keep(file, beside: beside, join: .messages),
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
      let messenger = Messenger(
        appName: appName, plan: plan, history: history,
        calendar: { Calendar.autoupdatingCurrent }, save: { if gate.isOpen { store.write($0) } })
      return MessageParts(
        messages: messenger,
        outbox: Postbox(messenger, centre: GatedCentre(centre: PhoneNotifications(), gate: gate)))
    }

    /// What's wrong with the app itself, for the pages. It asks whichever parts are in just then.
    public func trouble() -> any TroublePart {
      let about = AboutPhone.here
      return TroubleDesk(
        folders: folders, unsaved: { [self] in gate.withLock { $0 }.waiting.unsaved() },
        lost: { [self] in gate.withLock { $0 }.waiting.lost() },
        crashes: { CrashNotes.newest() }, about: (about.app, about.iOS, about.kind),
        door: { [self] in gate.withLock { $0 }.waiting.door })
    }

    public func saveWhatWaits() async { gate.withLock { $0 }.waiting.tryAgain() }

    public func friends() async -> FriendParts? {
      StandingIn.parts.contains(.friends) ? StandIn.friends() : nil
    }
  }
#endif
