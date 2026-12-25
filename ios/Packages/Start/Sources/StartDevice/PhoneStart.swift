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

  extension Starter {
    /// With this moment and the phone's own calendar.
    public func start() async -> Started {
      await start(at: Date(), in: .autoupdatingCurrent)
    }
  }

  /// The real parts on this iPhone. It decides nothing: `Starter` has the order.
  public struct PhoneStart: StartingPhone {
    private let folders: Folders?
    private let places: @Sendable () async -> Bool

    /// `places` stops watching every place, from the one object that may.
    public init(places: @escaping @Sendable () async -> Bool) {
      folders = Folders.onPhone(isApp: true)
      self.places = places
    }

    public func prepareFolders() async -> Bool { folders?.prepare() ?? false }

    public func finishDeletion(at now: Date) async -> EraseResult? {
      guard let folders else { return nil }
      // No box can exist while the post office stands in. A real one must be given to this with a
      // time limit, because a launch doesn't wait on the network.
      let phone = EraseOnPhone(folders: folders, lock: {}, places: places, box: nil)
      return await DeleteEverything(phone: phone, shared: folders.shared)?.goOn(at: now)
    }

    public func lock() async -> LockSeat? {
      StandingIn.parts.contains(.lock) ? .standIn(StandIn.lock()) : nil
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
    public func stopEarlierPlaces() async { _ = await places() }

    public func clearEarlier() async {
      EarlierOnPhone.takeDownLock()
      await EarlierOnPhone.takeDownTheRest()
    }

    public func plan(lock: any LockPart, keeps: Bool) async -> (any PlanPart)? {
      guard keeps else { return StandIn.plan() }
      return folders.map {
        Planner(folder: $0.kept, lock: lock, calendar: { Calendar.autoupdatingCurrent })
      }
    }

    public func messages(plan: any PlanPart, keeps: Bool) async -> MessageParts? {
      guard keeps else { return StandIn.messages() }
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
        calendar: { Calendar.autoupdatingCurrent }, save: { store.write($0) })
      return MessageParts(
        messages: messenger, outbox: Postbox(messenger, centre: PhoneNotifications()))
    }

    public func friends() async -> FriendParts? {
      StandingIn.parts.contains(.friends) ? StandIn.friends() : nil
    }
  }
#endif
