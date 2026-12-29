import Foundation
import Promises

extension Circle {
  /// What the pages, the widget and a notification are given. Only from what's kept and the clock.
  public func now(at now: Date, in calendar: Calendar) -> FriendsNow {
    var circle = self
    circle.pass(now, calendar)
    return circle.settled(at: now, calendar)
  }

  private func settled(at now: Date, _ calendar: Calendar) -> FriendsNow {
    let tonight = Night(containing: now, in: calendar)
    let all = place == .elsewhere ? [] : ordered(at: now, calendar)
    let shown = isChecking ? [] : all
    var windows: [UUID: FriendWindow] = [:]
    var notes: [UUID: Note] = [:]
    var said: [UUID: [Note]] = [:]
    for person in all {
      // Someone quiet is only a window and a clock here too.
      windows[person.id] = Hours.window(
        of: person.seen, goodnight: person.isQuiet ? nil : person.goodnight, at: now, calendar)
      guard !isChecking else { continue }
      notes[person.id] = person.notes.last?.note
      said[person.id] = Note.allCases.filter { note in
        person.sent.contains {
          $0.note == note && $0.night == Hours.night(of: note, at: now, calendar)
        }
      }
    }
    let saying = shown.filter {
      !$0.goToBedIsDone
        && $0.goToBed.map { Hours.showsGoToBed(taken: $0, at: now, calendar) } == true
    }
    func present(_ gift: Gift) -> FriendsNow.Present {
      .init(id: gift.id, friend: gift.friend, window: gift.window, receipt: gift.receipt)
    }
    func invited(_ asked: Asked) -> FriendsNow.Invited {
      .init(
        id: asked.answer, name: asked.name, link: asked.isOver ? nil : asked.link,
        hasEnded: asked.isOver)
    }
    return FriendsNow(
      place: placeNow, friends: shown.map { friend($0, tonight) },
      toCheck: isChecking ? all.filter(\.mustCheck).map { friend($0, tonight) } : [],
      windows: windows, notes: notes,
      goToBed: saying.map(\.id), turnIns: turnIns.all,
      lent: presents.last { !$0.isGift }.map(present),
      gifts: presents.filter { $0.isGift && !$0.isPutAway }.map(present),
      allGifts: presents.filter(\.isGift).map(present),
      invited: asked.map(invited),
      unanswered: unanswered.sorted { $0.key < $1.key }.map {
        .init(id: $0.key, name: $0.value, hasEnded: true)
      },
      justHung: shown.filter(\.isNew).map(\.id), mayChooseWindow: extra == .owed,
      wantsBack: returning.map { .init(id: $0.id, name: $0.name, hasEnded: true) },
      listWasLost: hasLostLeft, said: said, isFull: isFull(on: tonight),
      mayWrite: Hours.mayWrite(now, calendar),
      stillSending: Set(
        all.filter { person in letters.contains { $0.box == person.box && !$0.content.isThanks } }
          .map(\.id)),
      unsent: Set(
        all.filter { person in
          person.unsentUntil.map { $0 <= now && now < $0.addingTimeInterval(3 * 86400) } == true
        }.map(\.id)),
      settings: settings)
  }

  private var placeNow: FriendsNow.Place {
    switch place {
    case .off: .off
    case .looking: .looking
    case .elsewhere: .elsewhere
    case .here: .here
    }
  }

  private func friend(_ person: Person, _ tonight: Night) -> Friend {
    Friend(
      id: person.id, name: person.name, look: person.seen.look, timeZone: person.seen.timeZone,
      goesOutAt: person.seen.goesOutAt, saidGoodnight: person.goodnight, pinned: person.isPinned,
      isQuiet: person.isQuiet, mayTellMe: person.mayTellMe, since: person.since)
  }

  /// Theirs alone: nobody else ever sees where they stand. By nights and notes, never by when.
  private func ordered(at now: Date, _ calendar: Calendar) -> [Person] {
    let first = Night(containing: now, in: calendar)
      .adding(-Numbers.touchNights, in: calendar)
    let byTouch = people.sorted { a, b in
      func count(_ person: Person) -> Int {
        person.swaps.filter { $0.night > first }.map(\.count).reduce(0, +)
      }
      let (x, y) = (count(a), count(b))
      return x != y ? x > y : (a.since, a.id.uuidString) < (b.since, b.id.uuidString)
    }
    guard case .myOrder(let ids) = settings.showFirst else { return byTouch }
    var placed: [Person] = []
    for id in ids where !placed.contains(where: { $0.id == id }) {
      placed += byTouch.filter { $0.id == id }
    }
    return placed + byTouch.filter { person in !ids.contains(person.id) }
  }
}

extension NoteContent {
  /// Said for this person, who tapped nothing for it, so no page shows that it's waiting.
  var isThanks: Bool {
    if case .gotGift = self { true } else { false }
  }
}
