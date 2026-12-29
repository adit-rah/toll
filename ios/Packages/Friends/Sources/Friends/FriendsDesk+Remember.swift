import Foundation
import Promises

/// What comes along to someone's next iPhone about one friend, in their iCloud Keychain. Never a name,
/// and no note: those stay on this phone. A field added from now on is optional.
struct Remembered: Codable, Sendable, Equatable {
  var box: BoxAddress
  var theirPass: WritePass
  var myPass: WritePass
  var isSure: Bool
  var seen: Seen
  var told: Seen?
  var since: Night
  var isPinned: Bool
  var mayTellMe: Bool
  var reads: Int?
  /// Left quiet. Missing in what an earlier version wrote.
  var isQuiet: Bool?
  var linkPass: WritePass?
  /// Not a friend: someone taken down who hasn't been told yet, so another iPhone can tell them.
  var takingDown: Bool?

  init(_ person: Person) {
    box = person.box
    theirPass = person.theirPass
    myPass = person.myPass
    isSure = person.isSure
    seen = person.next ?? person.seen
    told = person.told
    since = person.since
    isPinned = person.isPinned
    mayTellMe = person.mayTellMe
    reads = person.reads
    isQuiet = person.isQuiet
    linkPass = person.linkPass
  }

  var person: Person {
    var person = Person(
      name: "", box: box, theirPass: theirPass, myPass: myPass, isSure: isSure, seen: seen,
      since: since)
    renew(&person)
    return person
  }

  func renew(_ person: inout Person) {
    person.theirPass = theirPass
    person.myPass = myPass
    person.isSure = isSure
    person.seen = seen
    person.next = nil
    person.changesOn = nil
    person.told = told
    person.isPinned = isPinned
    person.mayTellMe = mayTellMe
    person.reads = reads
    person.isQuiet = isQuiet ?? false
    person.linkPass = linkPass
  }

  /// The same for the same friend, so it's written only when something changed. `old` is what's there:
  /// another of their iPhones may have a newer version, and what that one added stays.
  func data(over old: Data?) -> Data? {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    let decoder = JSONDecoder()
    guard let new = try? encoder.encode(self) else { return nil }
    guard let old, let read = try? decoder.decode(Remembered.self, from: old),
      let known = try? encoder.encode(read),
      let all = try? Unread.write(
        decoder.decode(Unread.self, from: new), over: decoder.decode(Unread.self, from: old),
        known: decoder.decode(Unread.self, from: known))
    else { return new }
    return try? encoder.encode(all)
  }
}

extension FriendsDesk {
  func remember() async {
    await finishTakeDowns()
    await keepTakeDowns()
    // Only someone who has been told of a pass has one that's allowed.
    for var person in circle.people
    where (person.told != nil || person.isQuiet) && !person.isGone {
      if person.isQuiet {
        guard let kept = await quietPass(person) else { continue }
        person.myPass = kept
      }
      guard let about = Remembered(person).data(over: person.remembered),
        about != person.remembered
      else { continue }
      if person.isQuiet, (try? await letters.allow(person.myPass)) == nil { continue }
      guard (try? await letters.remember(about, for: person.myPass)) != nil else { continue }
      change {
        guard let n = $0.index(person.id) else { return false }
        $0.people[n].remembered = about
        return true
      }
    }
  }

  /// On a new iPhone they come one by one. Whoever was removed isn't among them.
  /// Someone left quiet is remembered under a pass that nobody is ever given, since theirs is
  /// cancelled and takes what was remembered with it. Nil until it has been.
  private func quietPass(_ person: Person) async -> WritePass? {
    if (circle.toRefuse + circle.toEnd).contains(person.myPass) { return nil }
    guard let isCancelled = try? await letters.isCancelled(person.myPass) else { return nil }
    guard isCancelled else { return person.myPass }
    let pass = newPass()
    let isKept = change {
      guard let n = $0.index(person.id), $0.people[n].isQuiet else { return false }
      $0.people[n].myPass = pass
      $0.people[n].remembered = nil
      return true
    }
    return isKept ? pass : nil
  }

  /// Until a take down has left this iPhone, it's in iCloud too, under a pass nobody is ever given.
  private func keepTakeDowns() async {
    for one in circle.takingDown where !one.isKept {
      // Offline the pass is still written down, which is what remembering asks for.
      try? await letters.allow(one.friend.myPass)
      guard let about = one.friend.data(over: nil),
        (try? await letters.remember(about, for: one.friend.myPass)) != nil
      else { continue }
      change {
        guard let n = $0.takingDown.firstIndex(of: one) else { return false }
        $0.takingDown[n].isKept = true
        return true
      }
    }
  }

  func finishTakeDowns() async {
    for one in circle.takingDown {
      let box = one.friend.box
      guard !circle.letters.contains(where: { $0.box == box && $0.content == .takeDown }),
        (try? await letters.isWaiting(to: box)) == false
      else { continue }
      if one.isKept, (try? await letters.end(one.friend.myPass)) == nil { continue }
      change {
        $0.takingDown.removeAll { $0 == one }
        return true
      }
    }
  }

  func bringBack(at now: Date) async {
    guard let abouts = try? await letters.remembered(), !abouts.isEmpty else { return }
    let calendar = calendar()
    change { circle in
      circle.pass(now, calendar)
      for about in abouts { circle.bringBack(about, at: now) }
      return true
    }
  }
}

extension Circle {
  mutating func bringBack(_ about: Data, at now: Date) {
    guard let friend = try? JSONDecoder().decode(Remembered.self, from: about) else { return }
    if friend.takingDown == true {
      takeDownAgain(friend, at: now)
      return
    }
    guard !left.contains(friend.box.publicKey), !(toRefuse + toEnd).contains(friend.myPass) else {
      return
    }
    if let n = index(key: friend.box.publicKey) {
      // Another of this person's iPhones has written since this one did, so it knows better how
      // they write to each other.
      guard about != people[n].remembered, !people[n].isQuiet, !people[n].isGone else { return }
      // What was kept under the link's pass, when a newer one has taken its place here.
      if friend.myPass == friend.linkPass, people[n].linkPass == friend.linkPass,
        people[n].myPass != friend.myPass
      {
        return
      }
      friend.renew(&people[n])
      people[n].remembered = about
      return
    }
    guard people.count < Numbers.mostFriends else { return }
    var person = friend.person
    person.remembered = about
    person.mustCheck = checksAll
    people.append(person)
    settings.takeBack(friend.told)
    // Their first friend brought its window long ago.
    if extra == .none { extra = .chosen }
  }
}

extension FriendSettings {
  /// What friends were last told is what this person had chosen. Without it, a choice to share less
  /// would be undone by a new iPhone.
  fileprivate mutating func takeBack(_ told: Seen?) {
    guard look == nil, let told else { return }
    look = told.look
    sharesTimeZone = told.timeZone != nil
    if let hour = told.goesOutAt {
      goodnight = .byItself
      goesOutAt = hour
    }
  }
}
