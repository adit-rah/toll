#if os(macOS)
  import AppKit
  import Pages
  import Promises
  import StageRules
  import StandIns
  import SwiftUI
  import Testing

  @testable import Stage

  /// A page that stands looks as it does when it's the first one opened, whatever came before it: its
  /// whole view, and once. Every view but the first lay under the color of the ground, and no rule could
  /// see it, so here the stage is drawn.
  @MainActor @Suite struct AtRestTests {
    enum Step: Sendable {
      case open(PageID)
      case night, evening
      case lessMotion(Bool)
      /// How long until the next one: long enough to be there, or on its way still.
      static let waits: [Double] = [0.02, 0.1, 0.25, 0.8]
    }

    nonisolated static let less: [Step] = [.lessMotion(true)]
    nonisolated static let rows: [[Step]] = [
      // A page for reading and back, a question and back, and one question after another.
      [.open(.list), .open(.tonight)],
      [.open(.question), .open(.tonight)],
      [.open(.question), .open(.other), .open(.list), .open(.other)],
      [.open(.list), .open(.settings), .open(.question)],
      // The lock, its undoing, and both on a page that isn't Tonight.
      [.night], [.night, .evening], [.open(.question), .night, .evening, .open(.tonight)],
      // Someone changes the setting on the way.
      [.open(.question), .lessMotion(true), .open(.tonight), .lessMotion(false), .open(.other)],
      [.night, .lessMotion(true), .evening, .open(.list), .lessMotion(false), .open(.tonight)],
    ]

    @Test(arguments: rows.indices, [false, true])
    func aPageAtRestIsTheWholePage(row: Int, lessMotion: Bool) async throws {
      await Turns.take()
      defer { Turns.give() }
      let steps = (lessMotion ? Self.less : []) + Self.rows[row]
      // All at once, since most of it is waiting.
      let phones = Step.waits.map { (wait: $0, phone: Phone()) }
      for (_, phone) in phones { _ = try await phone.still() }
      let taken = phones.map { wait, phone in
        Task {
          for step in steps {
            phone.take(step)
            try? await Task.sleep(for: .seconds(wait))
          }
        }
      }
      for one in taken { await one.value }
      let last = try #require(phones.first).phone.now
      let whole = try await last.whole()
      #expect(whole.showsView == last.opened.hasView)
      for (wait, phone) in phones {
        let ends = try await phone.still()
        #expect(
          ends.differs(from: whole) < 0.002,
          "row \(row), a step each \(wait) s, less motion \(lessMotion): \(ends.apart(from: whole))"
        )
      }
    }
  }
#endif
