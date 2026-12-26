import Foundation
import Promises
import StandIns
import Synchronization
import Testing

@testable import Evening

struct TasksTests {
  private let night = Night(year: 2026, month: 12, day: 23)

  private func at(_ hour: Int, _ minute: Int = 0, days: Int = 0) -> Snapshot {
    var now = Snapshot.standIn(at: .init(hour, minute))
    now.now = night.adding(days, in: now.calendar).date(at: .init(hour, minute), in: now.calendar)!
    return now
  }

  private func made(_ book: Book = Book()) throws -> (Evening, URL) {
    let folder = FileManager.default.temporaryDirectory.appending(path: "tasks-\(UUID())")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return (try #require(Evening(.evening, in: folder, reminders: book)), folder)
  }

  private func seen(_ evening: Evening, _ snapshot: Snapshot) -> [String] {
    var snapshot = snapshot
    evening.fill(&snapshot)
    return snapshot.tasks.map(\.text)
  }

  @Test func writtenAtNightItIsThereInTheMorningAndGoneWhenTheDayEnds() async throws {
    let (evening, folder) = try made()
    defer { try? FileManager.default.removeItem(at: folder) }
    let saved = await evening.carryOut(.saveTask(id: UUID(), text: " Post the form "), at(22, 50))
    #expect(saved)
    #expect(seen(evening, at(7)) == ["Post the form"])
    #expect(seen(evening, at(23, 30, days: 1)) == ["Post the form"])
    #expect(seen(evening, at(0, 30, days: 1)) == [])
  }

  @Test func oneWrittenAfterMidnightIsForThatSameDay() async throws {
    let (evening, folder) = try made()
    defer { try? FileManager.default.removeItem(at: folder) }
    let saved = await evening.carryOut(.saveTask(id: UUID(), text: "Milk"), at(1, 30))
    #expect(saved)
    #expect(seen(evening, at(9)) == ["Milk"])
  }

  @Test func keptForTomorrowItStaysAnotherDay() async throws {
    let (evening, folder) = try made()
    defer { try? FileManager.default.removeItem(at: folder) }
    let id = UUID()
    _ = await evening.carryOut(.saveTask(id: id, text: "Milk"), at(22))
    // Kept, at two in the afternoon of the next day.
    let kept = await evening.carryOut(.keepForTomorrow(id), at(14, days: 1))
    #expect(kept)
    #expect(seen(evening, at(9, days: 3)) == [])
    #expect(seen(evening, at(20, days: 2)) == ["Milk"])
  }

  @Test func aTimeGoesToRemindersAndFollowsTheTask() async throws {
    let book = Book()
    let (evening, folder) = try made(book)
    defer { try? FileManager.default.removeItem(at: folder) }
    let id = UUID()
    let now = at(22)
    let morning = night.adding(1, in: now.calendar).date(at: .init(12), in: now.calendar)
    _ = await evening.carryOut(.saveTask(id: id, text: "Milk"), now)
    #expect(book.entries.isEmpty)
    _ = await evening.carryOut(.remind(id, .init(9, 30)), now)
    let added = try #require(book.entries.values.first)
    #expect(added.text == "Milk")
    #expect(now.calendar.component(.hour, from: added.date) == 9)
    #expect(added.date > now.now && added.date < morning!)
    _ = await evening.carryOut(.saveTask(id: id, text: "Oat milk"), now)
    #expect(book.entries.values.map(\.text) == ["Oat milk"])
    _ = await evening.carryOut(.deleteTask(id), now)
    #expect(book.entries.isEmpty)
  }

  /// "Delete everything" says this on its page: only the reminders of tasks still in the app go.
  @Test func deletingEverythingTakesTheRemindersOfTheTasksThereAre() async throws {
    let book = Book()
    let (evening, folder) = try made(book)
    defer { try? FileManager.default.removeItem(at: folder) }
    for (text, days) in [("Milk", 0), ("Bread", 3)] {
      let id = UUID()
      _ = await evening.carryOut(.saveTask(id: id, text: text), at(22, days: days))
      _ = await evening.carryOut(.remind(id, .init(9, 30)), at(22, days: days))
    }
    #expect(Set(book.entries.values.map(\.text)) == ["Milk", "Bread"])
    await evening.removeReminders()
    #expect(book.entries.values.map(\.text) == ["Milk"])
  }

  @Test func emptyWordsAndOtherPartsCommandsChangeNothing() async throws {
    let (evening, folder) = try made()
    defer { try? FileManager.default.removeItem(at: folder) }
    let blank = await evening.carryOut(.saveTask(id: UUID(), text: "  "), at(22))
    let other = await evening.carryOut(.iWentOutside, at(22))
    #expect(!blank && !other)
    #expect(seen(evening, at(22)) == [])
  }
}

/// Reminders, held in memory.
final class Book: Reminders {
  private let kept = Mutex<[String: (text: String, date: Date)]>([:])
  var entries: [String: (text: String, date: Date)] { kept.withLock { $0 } }

  func add(_ text: String, at date: Date) async -> String? {
    let id = UUID().uuidString
    kept.withLock { $0[id] = (text, date) }
    return id
  }

  func remove(_ id: String) async { kept.withLock { $0[id] = nil } }
}
