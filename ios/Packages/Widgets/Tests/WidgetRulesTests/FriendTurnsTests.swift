import Foundation
import Promises
import Testing
import WidgetRules

private let toronto: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "America/Toronto") ?? .gmt
  return calendar
}()

private func date(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 10) -> Date {
  toronto.date(
    from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))
    ?? .distantPast
}

private func friends(_ count: Int, pinned: Set<Int> = [], wrote: [Int: Date] = [:])
  -> [FriendsWidgetNote.Entry]
{
  (0..<count).map { n in
    FriendsWidgetNote.Entry(
      id: UUID(uuid: (UInt8(n), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1)), name: "F\(n)",
      look: WindowLook(window: .openSea, shape: .arch, frame: .wood), pinned: pinned.contains(n),
      note: wrote[n].map { .init(.goodMorning, until: $0) })
  }
}

private let usual = UsualHours(every: .init(lock: TimeOfDay(23, 10), unlock: TimeOfDay(7)))

private func shown(_ all: [FriendsWidgetNote.Entry], _ places: Int, _ at: Date) -> [String] {
  FriendTurns.shown(all, places: places, at: at, in: toronto, usual: usual).map(\.name)
}

/// 30 days, the clocks going back included: everyone shows every day in every size, and the pinned
/// show all the time.
@Test(arguments: [1, 3, 6], [Set<Int>(), [4, 11]])
func everyoneShowsEveryDay(places: Int, pinned: Set<Int>) {
  let all = friends(20, pinned: pinned)
  let held = Set(pinned.sorted().prefix(places - 1).map { "F\($0)" })
  for day in 0..<30 {
    guard let morning = toronto.date(byAdding: .day, value: day, to: date(20, 7)) else { return }
    var seen: Set<String> = []
    var now = morning
    while now < morning.addingTimeInterval(24 * 3600) {
      let names = shown(all, places, now)
      #expect(names.count == places && Set(names).count == places)
      #expect(held.isSubset(of: Set(names)), "\(now)")
      seen.formUnion(names)
      now.addTimeInterval(5 * 60)
    }
    #expect(seen.count == 20, "day \(day): \(20 - seen.count) never showed")
  }
}

@Test func whoeverWroteComesFirstUntilTheNoteIsGone() {
  let all = friends(5, pinned: [0, 1], wrote: [4: date(10, 12)])
  #expect(shown(all, 3, date(10, 9)) == ["F4", "F0", "F1"])
  #expect(shown(all, 3, date(10, 18)).first == "F0")
}

@Test func fromThreeHoursBeforeTheLockNothingMoves() {
  let all = friends(8, pinned: [5])
  let settled = shown(all, 3, date(10, 20, 10))
  #expect(settled == ["F5", "F0", "F1"])
  var now = date(10, 20, 10)
  while now < date(11, 7) {
    #expect(shown(all, 3, now) == settled, "\(now)")
    now.addTimeInterval(20 * 60)
  }
}

@Test func theLastPlaceChangesAndTheOthersStay() {
  let all = friends(6)
  let early = shown(all, 3, date(10, 7, 30))
  let later = shown(all, 3, date(10, 11))
  #expect(early.prefix(2) == later.prefix(2))
  #expect(early.last != later.last)
}

@Test func nothingChangesBetweenTheMomentsNamed() {
  let all = friends(9, pinned: [2], wrote: [7: date(10, 13, 7)])
  let start = date(10, 6)
  let end = start.addingTimeInterval(30 * 3600)
  let moments =
    [start]
    + FriendTurns.changes(
      all, places: 3, from: start, to: end, in: toronto, usual: usual)
  var last = shown(all, 3, start)
  var now = start
  while now < end {
    let names = shown(all, 3, now)
    if names != last {
      #expect(
        moments.contains { now.timeIntervalSince($0) >= 0 && now.timeIntervalSince($0) < 60 },
        "\(now) changed unannounced")
    }
    last = names
    now.addTimeInterval(60)
  }
}

@Test func theNoteForTheWidgetSaysNothingOfSomeoneGoneQuiet() throws {
  var friend = Friend(
    id: UUID(), name: "Quill", look: WindowLook(window: .openSea, shape: .arch, frame: .wood),
    timeZone: nil, since: Night(year: 2026, month: 10, day: 1))
  friend.saidGoodnight = Night(year: 2026, month: 10, day: 9)
  friend.isQuiet = true
  let now = FriendsNow(
    place: .here, friends: [friend], notes: [friend.id: .bigDay], goToBed: [friend.id])
  let until = [friend.id: date(10, 12)]
  let note = try #require(
    FriendsWidgetNote(now, noteUntil: until, goToBedUntil: until))
  let entry = try #require(note.friends.first)
  #expect(entry.saidGoodnight == nil && entry.note == nil && entry.goToBedUntil == nil)
  for place in [FriendsNow.Place.off, .unread, .elsewhere] {
    #expect(FriendsWidgetNote(.init(place: place), noteUntil: [:], goToBedUntil: [:]) == nil)
  }
  // The page goes on showing them while iCloud is asked where they are.
  var looking = now
  looking.place = .looking
  #expect(FriendsWidgetNote(looking, noteUntil: until, goToBedUntil: until) == note)
}
