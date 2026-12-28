import Foundation
import FriendsDevice
import Promises
import SavedFiles
import StandIns
import Synchronization
import Testing

@testable import Friends

struct WidgetNoteTests {
  @Test func itHoldsWhatThePageShows() async throws {
    let two = try await Pair()
    let id = try two.ada.friend().id
    #expect(two.ada.shelf.note?.friends.map(\.id) == [id])
    #expect(two.ada.shelf.note?.friends.first?.name == "Samwise")
    two.clock.now = at(10, 21)
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    #expect(await two.sam.tap(.send(.goToBed, to: try two.sam.friend().id)))
    await two.ada.look()
    let entry = try #require(two.ada.shelf.note?.friends.first)
    #expect(entry.note?.note == two.ada.now.notes[id])
    #expect(entry.goToBedUntil == at(11, 5))
    // Answered, it's off the page and off the widget.
    await two.ada.tap(.doneWithGoToBed(id))
    #expect(two.ada.shelf.note?.friends.first?.goToBedUntil == nil)
    #expect(two.ada.shelf.drawn.last == two.ada.shelf.note)
  }

  /// The end in the note is the minute the page stops, in summer, winter and other zones, and on the
  /// nights the clocks change.
  @Test(arguments: Note.allCases, ["America/Toronto", "Asia/Tokyo", "Africa/Cairo", nil])
  func aNoteEndsWhenThePageDropsIt(_ note: Note, _ zone: String?) throws {
    let mine = calendar()
    for month in [(1, 10), (3, 13), (4, 29), (10, 28), (11, 6)] {
      let night = Night(year: 2027, month: month.0, day: month.1)
      let end = try #require(Hours.ends(note, about: night, from: zone, mine))
      for minutes in [-90.0, -30, -1] {
        let before = end.addingTimeInterval(minutes * 60)
        #expect(
          Hours.shows(note, about: night, from: zone, at: before, mine), "\(month) \(minutes)")
      }
      for minutes in [0.0, 1, 30, 90, 600, 1500] {
        let after = end.addingTimeInterval(minutes * 60)
        #expect(
          !Hours.shows(note, about: night, from: zone, at: after, mine), "\(month) \(minutes)")
      }
      let bed = try #require(Hours.goToBedEnds(taken: night, mine))
      #expect(Hours.showsGoToBed(taken: night, at: bed.addingTimeInterval(-1), mine))
      #expect(!Hours.showsGoToBed(taken: night, at: bed, mine))
    }
  }

  /// Whoever leaves is off the widget while the list still has them, so nothing can stop in between.
  @Test(arguments: [true, false]) func whoeverLeavesIsGoneFirst(quiet: Bool) async throws {
    let two = try await Pair()
    two.clock.now = at(10, 21)
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    await two.ada.look()
    let id = try two.ada.friend().id
    two.ada.shelf.state.withLock { $0.listAtClear = [] }
    #expect(await two.ada.tap(quiet ? .goQuiet(id) : .takeDown(id)))
    let list = try #require(two.ada.shelf.state.withLock { $0.listAtClear.first })
    #expect(list?.people.first?.isQuiet == false)
    #expect(two.ada.shelf.note?.friends.first?.note == nil)
    #expect((two.ada.shelf.note == nil) == !quiet)
    #expect(two.ada.shelf.drawn.last == two.ada.shelf.note)
  }

  /// With no room for the list they've left all the same, and with none for the note there's none.
  @Test func aFullPhoneNeverShowsWhoLeft() async throws {
    let two = try await Pair()
    let id = try two.ada.friend().id
    two.ada.store.state.withLock { $0.isFull = true }
    two.ada.shelf.state.withLock { $0.isFull = true }
    await two.ada.tap(.takeDown(id))
    #expect(two.ada.shelf.note == nil)
  }

  @Test func aNoteThatCouldntBeLeftIsTriedAgain() async throws {
    let two = try await Pair()
    two.ada.shelf.state.withLock { $0.isFull = true }
    two.clock.now = at(10, 21)
    #expect(await two.sam.tap(.send(.bigDay, to: try two.sam.friend().id)))
    await two.ada.look()
    #expect(two.ada.shelf.note == nil)
    two.ada.shelf.state.withLock { $0.isFull = false }
    await two.ada.look()
    #expect(two.ada.shelf.note?.friends.first?.note?.note == .bigDay)
  }

  @Test func turnedOffNobodyIsThere() async throws {
    let two = try await Pair()
    #expect(await two.ada.tap(.turnOff))
    #expect(two.ada.shelf.note == nil)
    #expect(two.ada.shelf.drawn.last == .some(nil))
  }

  /// It's written at each opening, whatever an earlier version left, and not while the list is shut.
  @Test func eachOpeningWritesItAgain() async throws {
    let two = try await Pair()
    let note = two.ada.shelf.note
    two.ada.shelf.state.withLock { $0.note = nil }
    two.ada.restart()
    await two.ada.look()
    #expect(two.ada.shelf.note == note && note != nil)
    two.ada.store.state.withLock { $0.shut = true }
    two.ada.restart()
    await two.ada.look()
    #expect(two.ada.shelf.note == nil)
  }

  /// Everything the widget is ever given over three days, looked at every half hour.
  private static func watch(_ two: Pair, _ step: (Int) async throws -> Void) async throws
    -> [FriendsWidgetNote?]
  {
    /// Not the light in the windows, which the widget works out by itself.
    func page() -> FriendsNow {
      var page = two.ada.now
      page.windows = [:]
      return page
    }
    let start = two.clock.now
    var last = page()
    for half in 0..<144 {
      two.clock.now = start.addingTimeInterval(Double(half) * 1800)
      try await step(half)
      let drawn = two.ada.shelf.drawn.count
      await two.both()
      // Nothing on the page is another since the last look, so the widget isn't drawn again either.
      if page() == last { #expect(two.ada.shelf.drawn.count == drawn, "\(half)") }
      last = page()
    }
    return two.ada.shelf.drawn
  }

  /// What a friend changes in the night isn't in it, and doesn't draw it, until the page shows it.
  @Test(arguments: [25, 28, 31, 35])
  func aChangeInTheNightCantBeSeen(half: Int) async throws {
    let two = try await Pair()
    let id = try two.sam.friend().id
    _ = try await Self.watch(two) { step in
      guard step == half else { return }
      await two.sam.tap(.setLook(rooftops))
      await two.sam.tap(.shareTimeZone(false))
      await two.sam.tap(.takeDown(id))
      let before = two.ada.shelf.drawn.count
      await two.both()
      await two.ada.look()
      #expect(two.ada.shelf.drawn.count == before)
    }
    // The first three are in the small hours, when a take down reaches nobody.
    #expect((two.ada.shelf.note == nil) == (half == 35))
  }

  /// The same on their widget as with a friend who writes nothing.
  @Test func goingQuietCantBeToldFromTheWidget() async throws {
    var seen: [[FriendsWidgetNote?]] = []
    for goes in [true, false] {
      let two = try await Pair()
      if goes { #expect(await two.sam.tap(.goQuiet(try two.sam.friend().id))) }
      seen.append(try await Self.watch(two) { _ in })
    }
    #expect(seen[0].map { $0?.friends.map(\.look) } == seen[1].map { $0?.friends.map(\.look) })
  }

  @Test func theFileIsReadAsTheWidgetReadsIt() async throws {
    let two = try await Pair()
    let note = try #require(two.ada.shelf.note)
    let kept = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: kept) }
    let file = FriendsWidgetFile(kept: kept)
    #expect(file.clear())
    #expect(file.leave(note))
    let url = kept.appending(path: FriendsWidgetNote.name)
    let read = try JSONDecoder().decode(FriendsWidgetNote.self, from: Data(contentsOf: url))
    #expect(read == note)
    #expect(file.clear())
    #expect(!FileManager.default.fileExists(atPath: url.path))
    #expect(!Saved.friendsWidget.isInBackup)
  }
}
