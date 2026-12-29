import Foundation
import Promises

/// What's told to friends and to the post office. Every errand is written in the list until it's done,
/// and doing one twice changes nothing. Friends are told with a `Tap`. Without one only `goLate` says
/// anything, and only what can be held.
extension FriendsDesk {
  func look(at now: Date, late: Bool = true) async {
    guard circle.place == .here else { return }
    switch try? await letters.friendsHere() {
    case .elsewhere:
      isElsewhere()
      return
    // Turned off on another iPhone, or iCloud is away. The windows here still follow the clock.
    case .notFound:
      change {
        $0.place = .looking
        return true
      }
      return
    case .here, nil: break
    }
    change {
      $0.pass(now, self.calendar())
      return true
    }
    await dropCancelled(at: now)
    await bringBack(at: now)
    await cutOff()
    // Only with a list that could be read: whoever isn't on it is forgotten there.
    let waiting = circle.waiting
    if held.withLock({ $0.isReadable }),
      let received = try? await letters.read(friends: circle.keys.union(waiting)), !received.isEmpty
    {
      let isSaved = change {
        for note in received {
          $0.take(note, at: now, in: self.calendar(), pass: self.newPass)
        }
        return true
      }
      let taken = received.filter { !waiting.contains($0.sender) }
      if isSaved {
        // Before anything else: a link that's been answered has to stop being a link.
        await remember()
        try? await letters.done(Set(taken.map(\.id)))
      }
    }
    await settle()
    if late { await goLate(at: now) }
    await seeIfOffline()
  }

  /// What was tapped and didn't get there. All of it may be held, so when this runs says nothing.
  private func goLate(at now: Date) async {
    guard circle.place == .here, !circle.isChecking else { return }
    do { try await answerLinks(at: now, nil) } catch {}
    do { try await sendLetters(at: now, nil) } catch {}
    try? await letters.flush()
    await finishTakeDowns()
  }

  private func seeIfOffline() async {
    let since = (try? await letters.failingSince()) ?? nil
    held.withLock { $0.isOffline = since != nil }
  }

  /// Someone removed on another of this person's iPhones is gone here too.
  private func dropCancelled(at now: Date) async {
    for person in circle.people where !person.isQuiet && !person.isGone {
      guard (try? await letters.isCancelled(person.myPass)) == true else { continue }
      change { circle in
        guard let n = circle.index(person.id), circle.people[n].myPass == person.myPass else {
          return false
        }
        circle.people.remove(at: n)
        circle.letters.removeAll { $0.box == person.box }
        circle.turnIns.forget(person.id)
        circle.remember(left: person.box.publicKey)
        circle.endLinks()
        return true
      }
    }
  }

  /// What only the server is told.
  func settle() async {
    guard circle.place == .here else { return }
    await cutOff()
    await remember()
  }

  /// After a command. Without a tap, nothing is for a friend.
  func carry(_ tap: Tap?, at now: Date) async {
    guard circle.place == .here else { return }
    // First, and at any hour: it's what stops someone.
    await cutOff()
    // At any hour: what can't be read now is held for a fixed one, and nothing else is written.
    if let tap, !circle.isChecking {
      change {
        $0.giveAgain(to: tap.to, at: now, self.calendar())
        $0.renewPasses(to: tap.to, at: now, self.calendar(), pass: self.newPass)
        return true
      }
      // One that can't be done doesn't stop the others.
      do { try await answerLinks(at: now, tap) } catch {}
      do { try await greet(at: now, tap) } catch {}
      do { try await sendLetters(at: now, tap) } catch {}
      do { try await tellChanges(at: now, tap) } catch {}
    }
    await seeWhatWent(at: now)
    await remember()
    await seeIfOffline()
  }

  /// A later tap may have taken something written along. One whose evening ended first stays marked.
  private func seeWhatWent(at now: Date) async {
    for person in circle.people where person.unsentUntil.map({ $0 > now }) == true {
      guard (try? await letters.isWaiting(to: person.box, writtenOnly: true)) == false else {
        continue
      }
      change {
        guard let n = $0.index(person.id) else { return false }
        $0.people[n].unsentUntil = nil
        return true
      }
    }
  }

  private func cutOff() async {
    for pass in circle.toRefuse {
      try? await letters.refuse(pass)
      await cross(pass, off: \.toRefuse)
    }
    for pass in circle.toEnd {
      try? await letters.end(pass)
      await cross(pass, off: \.toEnd)
    }
    for box in circle.toDrop {
      guard (try? await letters.dropWaiting(to: box)) != nil else { continue }
      change(evenUnsaved: true) {
        $0.toDrop.removeAll { $0 == box }
        return true
      }
    }
  }

  /// Once it's written down there, the post office tells the server by itself.
  private func cross(
    _ pass: WritePass, off list: WritableKeyPath<Circle, [WritePass]> & Sendable
  ) async {
    guard (try? await letters.isCancelled(pass)) == true else { return }
    change(evenUnsaved: true) {
      $0[keyPath: list].removeAll { $0 == pass }
      return true
    }
  }

  private func hello(_ person: Person, answering: String?) -> (NoteContent, Seen)? {
    guard let box = circle.box, let mine = circle.mine(calendar()) else { return nil }
    let content = NoteContent.hello(
      .init(
        box: box, pass: person.myPass, look: mine.look, timeZone: mine.timeZone,
        answering: answering))
    // The hour it goes out isn't in a hello, so they still have the one they were told.
    return (
      content,
      Seen(look: mine.look, timeZone: mine.timeZone, goesOutAt: person.told?.goesOutAt)
    )
  }

  /// Said again with a later night's tap until they've written, since a note ends in two days.
  private func answerLinks(at now: Date, _ tap: Tap?) async throws(PostError) {
    let tonight = Night(containing: now, in: calendar())
    let byDay = Hours.mayWrite(now, calendar())
    for answer in circle.answered
    where tap.map({
      $0.to.contains(answer.link.box) && (answer.sent != tonight || (answer.held == true && byDay))
    }) ?? (answer.sent == nil) {
      guard let person = circle.people.first(where: { $0.box == answer.link.box }),
        let (content, told) = hello(person, answering: answer.link.answer)
      else { continue }
      try await allowNowOrLater(person.myPass)
      let sent = try await letters.send(
        content, to: person.box, pass: answer.link.pass, notAfter: soon(now), tap)
      guard sent != .not else { continue }
      change {
        if let n = $0.answered.firstIndex(of: answer) {
          $0.answered[n].sent = tonight
          $0.answered[n].held = sent == .waiting || tap == nil || !byDay
        }
        if let n = $0.index(person.id) { $0.people[n].told = told }
        return true
      }
    }
  }

  private func greet(at now: Date, _ tap: Tap) async throws(PostError) {
    for person in circle.people
    where tap.to.contains(person.box) && person.owesHello && !person.isGone && !person.isQuiet {
      guard let (content, told) = hello(person, answering: nil) else { continue }
      try await allowNowOrLater(person.myPass)
      _ = try await letters.send(
        content, to: person.box, pass: person.theirPass, notAfter: soon(now), tap)
      change {
        guard let n = $0.index(person.id), $0.people[n].myPass == person.myPass else {
          return false
        }
        $0.people[n].owesHello = false
        $0.people[n].told = told
        return true
      }
    }
  }

  /// The pass is written down before the server is asked, so it's told later if it can't be now.
  private func allowNowOrLater(_ pass: WritePass) async throws(PostError) {
    do { try await letters.allow(pass) } catch .notNow {} catch .offline {}
  }

  private func sendLetters(at now: Date, _ tap: Tap?) async throws(PostError) {
    let byDay = Hours.mayWrite(now, calendar())
    func isDue(_ letter: Circle.Letter) -> Bool {
      let mayGo = byDay || letter.content.mayWait
      return mayGo
        && tap.map { $0.to.contains(letter.box) }
          ?? (letter.content.mayWait && !letter.content.isThanks)
    }
    while let letter = circle.letters.first(where: isDue) {
      // They may have written back since, with a pass of their own.
      let pass = circle.people.first { $0.box == letter.box }?.theirPass ?? letter.pass
      do {
        let sent = try await letters.send(
          letter.content, to: letter.box, pass: pass, notAfter: letter.notAfter, tap)
        // Before it's off the list, so that no page can take it for sent in between.
        if sent == .waiting { held.withLock { $0.isOffline = true } }
        if letter.content.isWritten {
          change {
            guard let n = $0.people.firstIndex(where: { $0.box == letter.box }) else {
              return false
            }
            $0.people[n].unsentUntil = sent == .waiting ? letter.notAfter : nil
            return true
          }
        }
      } catch .notANote {
        // It never could go.
      }
      let done = change {
        guard let n = $0.letters.firstIndex(of: letter) else { return false }
        $0.letters.remove(at: n)
        return true
      }
      guard done else { return }
    }
  }

  private func tellChanges(at now: Date, _ tap: Tap) async throws(PostError) {
    for person in circle.people
    where tap.to.contains(person.box) && !person.isQuiet && !person.isGone && !person.owesHello {
      guard let mine = circle.mine(calendar()), let told = person.told, told != mine else {
        continue
      }
      var news: [NoteContent] = []
      if told.look != mine.look { news.append(.window(mine.look)) }
      if told.timeZone != mine.timeZone { news.append(.timeZone(mine.timeZone)) }
      if told.goesOutAt != mine.goesOutAt { news.append(.goesOutAt(mine.goesOutAt)) }
      for content in news {
        _ = try await letters.send(
          content, to: person.box, pass: person.theirPass, notAfter: soon(now), tap)
      }
      change {
        guard let n = $0.index(person.id) else { return false }
        $0.people[n].told = mine
        return true
      }
    }
  }

  private func soon(_ now: Date) -> Date { now.addingTimeInterval(Numbers.daysToGo * 86400) }
}
