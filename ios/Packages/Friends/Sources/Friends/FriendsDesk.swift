import Foundation
import Promises
import Synchronization

/// The friends part. A command changes the list here and saves it, and only then is anything sent, so a
/// phone that dies in between tells what it still has to with the next thing sent to the same friend. It never asks the lock anything, and
/// nothing it's told says what the lock did.
public final class FriendsDesk: FriendsPart {
  struct Held {
    var circle = Circle()
    var isReadable = true
    /// It never will be readable. Beginning again brings friends back from iCloud, without names.
    var isBroken = false
    var isOffline = false
    var wasNotSaved = false
    /// Only while the app is open: whoever comes back taps the link again.
    var newLink: InviteAnswer?
    var opened: URL?
    var shelved = Shelved()
  }
  let held = Mutex(Held())
  let store: any CircleStore
  let letters: Mail
  /// Nil where there's no widget.
  let shelf: (any WidgetShelf)?
  let calendar: @Sendable () -> Calendar
  let newPass: @Sendable () -> WritePass
  let wait: @Sendable () async throws -> ICloudWait
  /// How long whoever asked for something waits for it to be told. Nil is until it's done.
  let patience: Duration?
  let last = Mutex<Task<Void, Never>?>(nil)

  /// `newPass` makes one nobody could guess. `wait` gives iCloud its minute.
  public init(
    store: any CircleStore, letters: any LettersPart, shelf: (any WidgetShelf)? = nil,
    calendar: @escaping @Sendable () -> Calendar,
    newPass: @escaping @Sendable () -> WritePass, patience: Duration? = nil,
    wait: (@Sendable () async throws -> ICloudWait)? = nil
  ) {
    self.store = store
    self.letters = Mail(letters)
    self.shelf = shelf
    self.calendar = calendar
    self.newPass = newPass
    self.patience = patience
    self.wait = wait ?? { try await letters.waitForICloud() }
    held.withLock {
      $0.isReadable = false
      again(&$0)
    }
  }

  /// A list that couldn't be opened is tried again every time until it can.
  func again(_ held: inout Held) {
    guard !held.isReadable, !held.isBroken else { return }
    switch store.read() {
    case .nothing: held.isReadable = true
    case .circle(let circle):
      held.circle = circle
      held.isReadable = true
    case .shut: break
    case .broken: held.isBroken = true
    }
  }

  // MARK: What's shown

  public func now(at now: Date) -> FriendsNow {
    held.withLock { held in
      again(&held)
      guard held.isReadable else { return FriendsNow(place: .unread, mayWrite: false) }
      var shown = held.circle.now(at: now, in: calendar())
      shown.isOffline = held.isOffline
      shown.wasNotSaved = held.wasNotSaved
      shown.newLink = held.newLink
      shown.joining = held.opened.map { joining($0, held.circle, at: now) }
      return shown
    }
  }

  public func friends(at now: Date) -> [Friend] { self.now(at: now).friends }
  public func myLook() -> WindowLook? { held.withLock { $0.circle.settings.look } }
  public func goodnight() -> Goodnight { held.withLock { $0.circle.settings.goodnight } }
  public func showFirst() -> ShowFirst { held.withLock { $0.circle.settings.showFirst } }

  public func window(of friend: Friend, at now: Date) -> FriendWindow {
    Hours.window(
      of: Seen(look: friend.look, timeZone: friend.timeZone, goesOutAt: friend.goesOutAt),
      goodnight: friend.isQuiet ? nil : friend.saidGoodnight, at: now, calendar())
  }

  public func note(at now: Date) -> (from: Friend, Note)? {
    let shown = self.now(at: now)
    let from = shown.goToBed.first ?? shown.friends.first { shown.notes[$0.id] != nil }?.id
    guard let friend = shown.friends.first(where: { $0.id == from }) else { return nil }
    return (friend, shown.goToBed.isEmpty ? shown.notes[friend.id] ?? .goodnight : .goToBed)
  }

  // MARK: What's asked

  public func send(_ command: FriendCommand, at now: Date) async -> Bool {
    asked(at: now)
    switch command {
    case .begin: return await finish(command, at: now) { await self.begin(at: now) }
    case .startFresh:
      return await finish(command, at: now) { await self.wish(.startFresh, at: now) }
    case .useHere: return await finish(command, at: now) { await self.wish(.useMine, at: now) }
    case .turnOff: return await inTurn { await self.turnOff() }
    case .invite(let name):
      let answer = await invite(name, at: now)
      held.withLock { $0.newLink = answer }
      if case .link = answer { return true }
      return false
    case .openLink(let link):
      held.withLock { $0.opened = link }
      return true
    case .doneWithLink:
      held.withLock {
        $0.newLink = nil
        $0.opened = nil
      }
      return true
    case .acceptInvitation(let url, let name, let look):
      guard let link = letters.invitation(from: url) else { return false }
      let before = circle
      let accepted = change {
        $0.accept(link, named: name, look: look, at: now, in: self.calendar(), pass: self.newPass)
      }
      guard accepted else { return false }
      held.withLock { $0.opened = nil }
      let tap = tap(command, since: before, answering: link.box)
      // iCloud's list can take a minute, and their window goes up here without it. Detached, so
      // that the page's own hurry doesn't end it.
      if circle.place == .looking {
        await patiently(
          Task.detached {
            _ = await self.begin(at: now)
            await self.inTurn { await self.carry(tap, at: now) }
          })
        return true
      }
      await tellInTurn { await self.carry(tap, at: now) }
    default:
      let mustHold =
        switch command {
        case .goQuiet, .takeDown, .mayTell, .mayTellMeToGoToBed, .endInvitation: true
        default: false
        }
      let before = circle
      let done = change(evenUnsaved: mustHold) {
        $0.carryOut(command, at: now, in: self.calendar(), pass: self.newPass)
      }
      guard done else { return false }
      let tap = tap(command, since: before, answering: nil)
      await tellInTurn { await self.carry(tap, at: now) }
    }
    return true
  }

  /// Sets Friends up, and then says what this tap completes.
  private func finish(
    _ command: FriendCommand, at now: Date, _ setUp: () async -> Bool
  ) async -> Bool {
    guard await setUp() else { return false }
    let before = circle
    if let tap = tap(command, since: before, answering: nil) {
      await tellInTurn { await self.carry(tap, at: now) }
    }
    return true
  }

  private func tap(_ command: FriendCommand, since before: Circle, answering: BoxAddress?) -> Tap? {
    Tap(command, before: before, after: circle, answering: answering, in: calendar())
  }

  public func lookAgain(at now: Date) async {
    held.withLock {
      again(&$0)
      $0.shelved.at = now
      fillShelf(&$0)
    }
    await findOut(at: now)
    await inTurn {
      await self.finishClosing()
      await self.look(at: now)
    }
  }

  var circle: Circle { held.withLock { $0.circle } }

  /// Changes the list and saves it. With no room on the iPhone nothing changes, but someone who's
  /// leaving a friend has left all the same.
  @discardableResult
  func change(evenUnsaved: Bool = false, _ edit: (inout Circle) -> Bool) -> Bool {
    held.withLock { held in
      again(&held)
      guard held.isReadable else { return false }
      var next = held.circle
      guard edit(&next) else { return false }
      if next == held.circle { return true }
      clearShelf(before: next, &held)
      defer { fillShelf(&held) }
      let isSaved = store.write(next)
      held.wasNotSaved = !isSaved
      guard isSaved || evenUnsaved else { return false }
      held.circle = next
      return true
    }
  }
}
