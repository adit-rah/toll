import Foundation
import Promises

/// What's told to friends and to the post office. Every errand is written in the list until it's done,
/// and doing one twice changes nothing.
extension FriendsDesk {
  func look(at now: Date) async {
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
      if isSaved { try? await letters.done(Set(taken.map(\.id))) }
    }
    await runErrands(at: now)
    await remember()
    try? await letters.flush()
    await seeIfOffline()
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

  func runErrands(at now: Date) async {
    guard circle.place == .here else { return }
    // First, and at any hour: it's what stops someone.
    await cutOff()
    guard Hours.mayWrite(now, calendar()), !circle.isChecking else { return }
    change {
      $0.giveAgain(at: now, self.calendar())
      return true
    }
    // One that can't be done doesn't stop the others.
    do { try await answerLinks(at: now) } catch {}
    do { try await greet(at: now) } catch {}
    do { try await sendLetters() } catch {}
    do { try await tellChanges(at: now) } catch {}
    await seeIfOffline()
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

  private func answerLinks(at now: Date) async throws(PostError) {
    for answer in circle.answered where answer.notBefore <= now {
      guard let person = circle.people.first(where: { $0.box == answer.link.box }),
        let (content, told) = hello(person, answering: answer.link.answer)
      else { continue }
      try await letters.allow(person.myPass)
      _ = try await letters.send(
        content, to: person.box, pass: answer.link.pass, notAfter: soon(now))
      change {
        $0.answered.removeAll { $0 == answer }
        if let n = $0.index(person.id) { $0.people[n].told = told }
        return true
      }
    }
  }

  private func greet(at now: Date) async throws(PostError) {
    for person in circle.people where person.owesHello && !person.isGone && !person.isQuiet {
      guard let (content, told) = hello(person, answering: nil) else { continue }
      try await letters.allow(person.myPass)
      _ = try await letters.send(
        content, to: person.box, pass: person.theirPass, notAfter: soon(now))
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

  private func sendLetters() async throws(PostError) {
    while let letter = circle.letters.first {
      // They may have written back since, with a pass of their own.
      let pass = circle.people.first { $0.box == letter.box }?.theirPass ?? letter.pass
      do {
        let sent = try await letters.send(
          letter.content, to: letter.box, pass: pass, notAfter: letter.notAfter)
        // Before it's off the list, so that no page can take it for sent in between.
        if sent == .waiting { held.withLock { $0.isOffline = true } }
      } catch .notANote {
        // It never could go.
      }
      let done = change {
        guard $0.letters.first == letter else { return false }
        $0.letters.removeFirst()
        return true
      }
      guard done else { return }
    }
  }

  private func tellChanges(at now: Date) async throws(PostError) {
    for person in circle.people
    where person.isSure && !person.isQuiet && !person.isGone && !person.owesHello {
      guard let mine = circle.mine(calendar()), let told = person.told, told != mine else {
        continue
      }
      var news: [NoteContent] = []
      if told.look != mine.look { news.append(.window(mine.look)) }
      if told.timeZone != mine.timeZone { news.append(.timeZone(mine.timeZone)) }
      if told.goesOutAt != mine.goesOutAt { news.append(.goesOutAt(mine.goesOutAt)) }
      for content in news {
        _ = try await letters.send(
          content, to: person.box, pass: person.theirPass, notAfter: soon(now))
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
