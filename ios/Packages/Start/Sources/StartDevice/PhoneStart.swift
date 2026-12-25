#if os(iOS)
  import EarlierFiles
  import Foundation
  import Messages
  import MessagesDevice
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

  /// The lock on this iPhone, brought by whoever may load it.
  public struct AppLock: Sendable {
    /// `phone` is this iPhone's own mark.
    let make: @Sendable (_ phone: String?) -> any StartingLock
    /// Every shield of the lock's off, with no file and no timer.
    let openAll: @Sendable () -> Void

    public init(
      make: @escaping @Sendable (_ phone: String?) -> any StartingLock,
      openAll: @escaping @Sendable () -> Void
    ) {
      self.make = make
      self.openAll = openAll
    }
  }

  /// The real parts on this iPhone. It decides nothing: `Starter` has the order.
  public final class PhoneStart: StartingPhone {
    /// What the parts handed out now write through.
    private let gate = Mutex(Gate())
    private let folders: Folders?
    private let places: EraseOnPhone.Places

    private let appLock: AppLock

    public init(lock: AppLock) {
      appLock = lock
      folders = Folders.onPhone(isApp: true)
      places = EraseOnPhone.Places(
        stopAll: {
          await PlaceMonitor.shared.stopWatching()
          return true
        },
        names: { await PlaceMonitor.shared.names() },
        stop: {
          await PlaceMonitor.shared.stopWatching($0)
          return true
        })
    }

    public func prepareFolders() async -> Bool { folders?.prepare() ?? false }

    public func finishDeletion(at now: Date) async -> EraseResult? {
      await deletion(at: now)?.goOn(at: now)
    }

    public func deleteEverything(at now: Date) async -> EraseResult? {
      await deletion(at: now)?.start(at: now)
    }

    private func deletion(at now: Date) -> DeleteEverything? {
      guard let folders else { return nil }
      // No box can exist while the post office stands in. A real one must be given to this with a
      // time limit, because a launch doesn't wait on the network.
      let make = appLock.make
      let phone = EraseOnPhone(
        folders: folders,
        // No mark: nothing is to be written on the way out.
        lock: { await forgetting(make(nil), at: now) }, places: places, box: nil)
      return DeleteEverything(phone: phone, shared: folders.shared)
    }

    public func openEverything() async {
      appLock.openAll()
      EraseOnPhone.openShields()
    }

    public func letGo() async {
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
        }, at: now, in: calendar)
    }

    /// The nights pages look back over, from the file of all nights.
    public func pastNights(at now: Date, in calendar: Calendar) -> [PastNight] {
      folders.flatMap { NightsFile(kept: $0.kept) }?.read()?.past(84, at: now, in: calendar) ?? []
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
      guard let folders, let copies = Keychain().earlierNights() else { return nil }
      return EarlierFolder(shared: folders.shared).nights(copies: copies, in: calendar)
    }

    public func lock() async -> LockSeat? {
      .real(appLock.make(Keychain().mark.current(new: UUID().uuidString)))
    }

    public func readEarlier(in calendar: Calendar) async -> EarlierFolder.Found {
      // The copies are part of telling whether it was ever here.
      guard let folders, let copies = Keychain().earlierNights() else { return .shut }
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
      return folders.map {
        Planner(
          store: GatedPlan(file: PlanFile(folder: $0.kept), gate: gate), lock: lock,
          calendar: { Calendar.autoupdatingCurrent })
      }
    }

    public func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
      guard keeps else { return StandIn.messages() }
      // Taken before the read, so that a part let go during a slow one can't write.
      let gate = gate.withLock { $0 }
      guard let folders, let store = SavedStore<History>(.messages, in: folders.kept),
        let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
      else { return nil }
      let history: History
      switch store.read() {
      case .value(let kept): history = kept
      case .nothing, .unreadable: history = History()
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

    public func friends() async -> FriendParts? {
      StandingIn.parts.contains(.friends) ? StandIn.friends() : nil
    }
  }
#endif
