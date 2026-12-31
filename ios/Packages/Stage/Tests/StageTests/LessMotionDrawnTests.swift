#if os(macOS)
  import Foundation
  import Pages
  import Promises
  import StageRules
  import StandIns
  import SwiftUI
  import Testing

  @testable import Stage

  /// Someone turns Reduce Motion on or off in the middle of things. Whatever was under way, it ends as
  /// one whole page.
  @MainActor @Suite struct LessMotionDrawnTests {
    typealias Act = @MainActor (Phone, _ wait: Double) async throws -> Void

    enum Life: String, CaseIterable, Sendable {
      case lockedUndoneAndLocked, lockedAndUndone, aTabDuringUndo, draggedAgain, theHour,
        leftHalfWay

      @MainActor var acts: [Act] {
        switch self {
        case .lockedUndoneAndLocked: [Self.night, Self.evening, Self.night]
        case .lockedAndUndone: [Self.night, Self.evening, Self.night, Self.evening]
        case .aTabDuringUndo:
          [Self.night, Self.evening, { phone, _ in phone.now.stage?.show(.settings) }]
        case .draggedAgain:
          [
            Self.list, { phone, _ in try await phone.drag(to: 60) },
            { phone, _ in try await phone.drag(to: 300) },
          ]
        case .theHour:
          [
            { phone, _ in phone.now.moment = .standIn(at: TimeOfDay(17, 0)) }, Self.question,
            { phone, _ in phone.now.stage?.refresh() }, Self.night,
          ]
        case .leftHalfWay:
          [
            Self.question, { phone, _ in phone.now.phase = .background },
            { phone, _ in phone.now.moment = Phone.night },
            { phone, _ in phone.now.phase = .active },
          ]
        }
      }

      private static let night: Act = { phone, _ in phone.turns(to: Phone.night) }
      private static let evening: Act = { phone, _ in phone.turns(to: Phone.evening) }
      private static let list: Act = { phone, _ in phone.take(.open(PageID("list"))) }
      private static let question: Act = { phone, _ in phone.take(.open(.question)) }
    }

    /// `on` is what it's turned to, before each of the acts in turn.
    @Test(arguments: Life.allCases, [false, true])
    func turnedInTheMiddleItEndsWhole(_ life: Life, on: Bool) async throws {
      let acts = life.acts
      for turned in acts.indices {
        let phones = AtRestTests.Step.waits.map { ($0, Phone(lessMotion: !on)) }
        try await Phone.rest()
        let lives = phones.map { wait, phone in
          Task {
            for (at, act) in acts.enumerated() {
              if at == turned { phone.now.lessMotion = on }
              try await act(phone, wait)
              try await Task.sleep(for: .seconds(wait))
            }
          }
        }
        for one in lives { try await one.value }
        // The light may be on its way for a while.
        try await Task.sleep(for: .seconds(8))
        for (wait, phone) in phones {
          let stage = try #require(phone.now.stage)
          let fresh = Phone(at: stage.pageID, phone.now.moment, lessMotion: on)
          try await Phone.rest()
          let (ends, first) = (try phone.drawn(), try fresh.drawn())
          #expect(
            ends.differs(from: first) < 0.002 && stage.shown.sheets.count == 1,
            """
            \(life), \(on) before act \(turned), \(wait) s each: \(stage.pageID.rawValue), \
            \(stage.shown.sheets.count) pages, at \(ends.apart(from: first))
            """)
          phone.close()
          fresh.close()
        }
      }
    }
  }

  extension Phone {
    /// A finger, in whole points, that lets go at the end.
    func drag(to across: Double) async throws {
      now.stage?.beginDragBack(width: 393)
      for step in 1...8 {
        now.stage?.dragBack(BackDrag(across: (across * Double(step) / 8).rounded(), down: 0))
        try await Task.sleep(for: .seconds(0.016))
      }
      now.stage?.endDragBack(BackDrag(across: across, down: 0), width: 393)
    }
  }
#endif
