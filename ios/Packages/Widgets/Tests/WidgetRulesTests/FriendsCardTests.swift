import Foundation
import Promises
import Testing
import WidgetRules
import Words

private func calendar(_ zone: String) -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
  return calendar
}

private let toronto = calendar("America/Toronto")
private var words: FriendsWords { FriendsWords(name: AppName.current) }

private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
  toronto.date(
    from: DateComponents(year: 2026, month: 10, day: day, hour: hour, minute: minute))
    ?? .distantPast
}

private func friend(
  _ name: String, zone: String? = nil, out: TimeOfDay? = nil, night: Night? = nil,
  bed: Date? = nil
) -> FriendsWidgetNote.Entry {
  .init(
    id: UUID(), name: name, look: WindowLook(window: .openSea, shape: .arch, frame: .wood),
    timeZone: zone, goesOutAt: out, saidGoodnight: night, goToBedUntil: bed)
}

private func note(_ friends: [FriendsWidgetNote.Entry]) -> FriendsWidgetNote? {
  let now = FriendsNow(place: .here)
  guard let empty = FriendsWidgetNote(now, noteUntil: [:], goToBedUntil: [:]),
    let data = try? JSONEncoder().encode(empty),
    var object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
    let list = try? JSONEncoder().encode(friends)
  else { return nil }
  object["friends"] = try? JSONSerialization.jsonObject(with: list)
  guard let whole = try? JSONSerialization.data(withJSONObject: object) else { return nil }
  return try? JSONDecoder().decode(FriendsWidgetNote.self, from: whole)
}

private func card(
  _ note: FriendsWidgetNote?, _ at: Date, places: Int = 3, locked: Bool = false,
  mayLock: DateInterval? = DateInterval(start: date(10, 20), end: date(11, 7))
) -> FriendsCard {
  FriendsCard.make(
    note, places: places, locked: locked, mayLock: mayLock, at: at, in: toronto, usual: nil,
    words: words)
}

@Test func withNoFileItShowsNobody() {
  for places in [1, 3, 6] {
    let none = card(nil, date(10, 20), places: places)
    #expect(none.tiles.isEmpty && none.goToBed == nil && none.empty != nil)
  }
}

/// In a friend's night the card is the same whether they said goodnight or not, and in their morning
/// and day the light is on whatever arrived.
@Test func nothingShowsThatAFriendIsUp() {
  let tonight = Night(year: 2026, month: 10, day: 10)
  let said = note([friend("Ana", zone: "Europe/Paris", night: tonight)])
  let silent = note([friend("Ana", zone: "Europe/Paris")])
  var now = date(10, 0)
  while now < date(12, 0) {
    let one = card(said, now).tiles.first?.window
    let other = card(silent, now).tiles.first?.window
    if other?.hour == .evening {
      #expect(other?.lightIsOn == true)
    } else {
      #expect(one == other, "\(now)")
    }
    now.addTimeInterval(15 * 60)
  }
}

@Test func theirClockDecidesTheSky() {
  let all = note([friend("Ana", zone: "Asia/Kolkata"), friend("")])
  let tiles = card(all, date(10, 15)).tiles
  #expect(tiles.map(\.there) == ["Night there", "Daytime there"])
  #expect(tiles.map(\.ahead) == [34200, 0])
  #expect(tiles.last?.name == "Friend")
}

@Test func goToBedTakesTheWideOneUntilItIsOver() {
  let all = note([friend("Sam", bed: date(11, 9)), friend("Noor")])
  let asked = card(all, date(10, 23)).goToBed
  #expect(asked?.says == "Sam says" && asked?.button == "Lock now")
  #expect(card(all, date(10, 23), locked: true).goToBed?.button == nil)
  #expect(card(all, date(10, 23), places: 1).goToBed == nil)
  #expect(card(all, date(11, 9)).goToBed == nil)
}

/// The app says when a friend's lock may be offered. Without that, or outside it, there's no button.
@Test func noButtonUnlessTheAppSaysSo() {
  let all = note([friend("Sam", bed: date(11, 9))])
  #expect(card(all, date(10, 23), mayLock: nil).goToBed?.button == nil)
  #expect(card(all, date(10, 19)).goToBed?.button == nil)
  let made = FriendsTimeline.make(
    all, places: 3, mayLock: DateInterval(start: date(10, 22, 7), end: date(10, 23)),
    from: date(10, 22), in: toronto, usual: nil, words: words)
  let offered = made.entries.filter { $0.card.goToBed?.button != nil }
  #expect(offered.map(\.at).min() == date(10, 22, 7))
  #expect(made.entries.last { $0.at > date(10, 23) }?.card.goToBed?.button == nil)
}

@Test func aLightGoesOutAtTheMinuteChosen() {
  let all = note([friend("Leo", out: TimeOfDay(22, 7))])
  let made = FriendsTimeline.make(
    all, places: 3, from: date(10, 21, 50), in: toronto, usual: nil, words: words)
  let out = made.entries.first { $0.card.tiles.first?.window.lightIsOn == false }
  #expect(out?.at == date(10, 22, 7))
  #expect(zip(made.entries, made.entries.dropFirst()).allSatisfy { $0.card != $1.card })
}

/// After a day with no new drawing, the Friends widget doesn't go on saying what time it is there.
@Test func theFriendsWidgetSaysNothingOfTheHourOnceItsDrawingRunsOut() {
  let note = note([friend("Sam", zone: "Asia/Tokyo")])
  let made = FriendsTimeline.make(
    note, places: 3, from: date(10, 10), in: toronto, usual: nil, words: words)
  #expect(made.entries.last?.at == made.again)
  #expect(made.entries.last?.card == FriendsCard())
}
