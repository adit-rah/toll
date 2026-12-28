import Foundation
import Promises

/// Which of someone's iPhones has their friends. It never moves, and no box is made, without their yes.
extension FriendsDesk {
  func begin(at now: Date) async -> Bool {
    if circle.place == .here { return true }
    // One that can't ever be read is begun again.
    held.withLock { held in
      guard held.isBroken else { return }
      held.isBroken = false
      held.isReadable = true
      held.circle = Circle()
      // Who was taken down went with it, and nobody comes back without a yes.
      held.circle.hasLostLeft = true
      held.circle.checksAll = true
    }
    let isSaved = change {
      if $0.place == .off { $0.place = .looking }
      if $0.wish == .none { $0.wish = .look }
      return true
    }
    guard isSaved, let waited = try? await wait(), waited.found else { return false }
    // A box held by another of their iPhones is asked about first.
    if (try? await letters.friendsHere()) == .elsewhere {
      isElsewhere()
      return false
    }
    return await wish(.useMine, at: now)
  }

  /// `late` is whether nobody has just tapped, so that what's still owed goes held. After a tap it's
  /// the tap that takes it, at once.
  func wish(_ wish: Circle.Wish, at now: Date, late: Bool = false) async -> Bool {
    let isSaved = change {
      $0.wish = wish
      return true
    }
    guard isSaved, await open(at: now) else { return false }
    await inTurn { await self.look(at: now, late: late) }
    return true
  }

  /// Finds out again where their friends are, and does what was asked for and couldn't be done.
  func findOut(at now: Date) async {
    let circle = circle
    guard circle.place == .looking || circle.place == .elsewhere else { return }
    if circle.wish == .useMine || circle.wish == .startFresh {
      if Hours.mayWrite(now, calendar()) { _ = await open(at: now) }
      return
    }
    switch try? await letters.friendsHere() {
    case .here:
      if circle.box == nil {
        _ = await wish(.useMine, at: now, late: true)
      } else {
        change {
          $0.place = .here
          $0.wish = .none
          return true
        }
      }
    case .elsewhere: isElsewhere()
    case .notFound, nil: break
    }
  }

  func isElsewhere() {
    change {
      $0.place = .elsewhere
      $0.wish = .none
      // Moving ended every link, and what waited here to go never goes.
      $0.endLinks()
      $0.letters = []
      return true
    }
  }

  private func open(at now: Date) async -> Bool {
    let isFresh = circle.wish == .startFresh
    guard let waited = isFresh ? .startFresh : try? await wait() else { return false }
    return await inTurn {
      let was = self.circle
      if was.place == .here { return true }
      let place = try? await self.letters.friendsHere()
      let box: BoxAddress
      do throws(PostError) {
        box = try await self.letters.openBox(deliverTo: nil, after: waited)
      } catch {
        if error == .movedAway { self.isElsewhere() }
        if error == .looking {
          self.change {
            $0.wish = .look
            return true
          }
        }
        // Anything else is tried again when the app is opened.
        return false
      }
      return self.change {
        // Friends know the old box alone: with a new one, each hangs a window again.
        if let old = $0.box, old != box {
          $0.people = []
          $0.letters = []
          $0.toRefuse = []
          $0.toEnd = []
          $0.toDrop = []
        }
        if was.place == .elsewhere { $0.endLinks() }
        // Another iPhone, or this one before, may have taken people down that this list never knew.
        if was.place == .elsewhere || (was.box == nil && place != .notFound) {
          $0.hasLostLeft = true
        }
        $0.box = box
        $0.place = .here
        $0.wish = .none
        return true
      }
    }
  }

  /// What a link that was opened is, by what's known now.
  func joining(_ url: URL, _ circle: Circle, at now: Date) -> FriendsNow.Joining {
    guard let link = letters.invitation(from: url) else { return .notALink }
    if link.box == circle.box { return .ownLink }
    if let n = circle.index(key: link.box.publicKey), !circle.people[n].isGone,
      !circle.people[n].isQuiet
    {
      return .alreadyFriends(circle.people[n].id)
    }
    let calendar = calendar()
    if circle.isFull(on: Night(containing: now, in: calendar)) { return .full }
    let seen = Seen(look: link.look, timeZone: link.timeZone)
    return .window(url, Hours.window(of: seen, goodnight: nil, at: now, calendar))
  }

  func invite(_ name: String, at now: Date) async -> InviteAnswer {
    await inTurn {
      let calendar = self.calendar()
      let tonight = Night(containing: now, in: calendar)
      let circle = self.circle
      guard circle.place == .here, !circle.isChecking, let mine = circle.mine(calendar) else {
        return .notHere
      }
      guard !circle.isFull(on: tonight) else { return .full }
      guard Hours.mayWrite(now, calendar) else { return .byDay }
      let link: Invitation
      do throws(PostError) {
        link = try await self.letters.invite(look: mine.look, timeZone: mine.timeZone)
      } catch {
        return switch error {
        case .notNow: .byDay
        case .tooMany: .full
        case .looking, .movedAway, .boxGone: .notHere
        case .notSaved: .notSaved
        case .offline, .refused, .notANote: .offline
        }
      }
      let url = self.letters.link(for: link)
      let isSaved = self.change {
        guard let url else { return false }
        $0.asked.append(
          Circle.Asked(
            answer: link.answer, name: Circle.tidy(name), pass: link.pass, link: url,
            made: tonight, shown: Seen(look: mine.look, timeZone: mine.timeZone)))
        return true
      }
      guard isSaved, let url else {
        // Nobody has the link, so nobody can answer it.
        try? await self.letters.refuse(link.pass)
        return .notSaved
      }
      return .link(url)
    }
  }

  /// Everything of friends goes from here at once. The server hears as soon as it can be reached.
  func turnOff() async -> Bool {
    held.withLock {
      clearShelf(before: Circle(), &$0)
      if $0.shelved.mustDraw { shelf?.drawAgain() }
    }
    var isTold = true
    do throws(PostError) { try await letters.closeBox() } catch {
      if error == .notSaved {
        held.withLock { fillShelf(&$0) }
        return false
      }
      // One that another iPhone holds is closed there.
      isTold = error == .movedAway || error == .boxGone
    }
    return held.withLock { held in
      again(&held)
      guard held.isReadable || held.isBroken else { return false }
      var empty = Circle()
      empty.settings.look = held.circle.settings.look
      empty.extra = held.circle.extra
      empty.keepGifts(of: held.circle)
      empty.mustClose = !isTold
      clearShelf(before: empty, &held)
      defer { fillShelf(&held) }
      guard store.write(empty) else { return false }
      held = Held(circle: empty, shelved: held.shelved)
      return true
    }
  }

  func finishClosing() async {
    guard circle.place == .off, circle.mustClose, (try? await letters.read(friends: [])) != nil
    else { return }
    change {
      $0.mustClose = false
      return true
    }
  }
}
