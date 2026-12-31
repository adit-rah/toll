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
      private static let list: Act = { phone, _ in phone.take(.open(.list)) }
      private static let question: Act = { phone, _ in phone.take(.open(.question)) }
    }

    /// `on` is what it's turned to, before each of the acts in turn.
    @Test(arguments: Life.allCases, [false, true])
    func turnedInTheMiddleItEndsWhole(_ life: Life, on: Bool) async throws {
      await Turns.take()
      defer { Turns.give() }
      for turned in life.acts.indices { try await live(life, turned: turned, on: on) }
    }

    /// The same on a phone that has little time for drawing: it leaves out most of what's between.
    @Test(arguments: Life.allCases) func onASlowPhoneItEndsWhole(_ life: Life) async throws {
      await Turns.take()
      defer { Turns.give() }
      let busy = Phone.busy()
      defer { busy.cancel() }
      try await live(life, turned: nil, on: false)
    }

    private func live(_ life: Life, turned: Int?, on: Bool) async throws {
      let phones = AtRestTests.Step.waits.map { ($0, Phone(lessMotion: turned != nil && !on)) }
      for (_, phone) in phones { _ = try await phone.still() }
      let lives = phones.map { wait, phone in
        Task {
          for (at, act) in life.acts.enumerated() {
            if at == turned { phone.now.lessMotion = on }
            try await act(phone, wait)
            try await Task.sleep(for: .seconds(wait))
          }
        }
      }
      for one in lives { try await one.value }
      for (wait, phone) in phones {
        let (ends, whole) = (try await phone.still(), try await phone.now.whole())
        #expect(
          ends.differs(from: whole) < 0.002,
          """
          \(life), \(on) before act \(turned ?? -1), \(wait) s each: \
          \(phone.now.stage?.pageID.rawValue ?? ""), at \(ends.apart(from: whole))
          """)
        phone.close()
      }
    }
  }

  extension Phone {
    /// A phone that has little time for drawing, until it's canceled.
    static func busy() -> Task<Void, Never> {
      Task {
        while !Task.isCancelled {
          let until = ContinuousClock.now + .milliseconds(90)
          while ContinuousClock.now < until {}
          try? await Task.sleep(for: .milliseconds(15))
        }
      }
    }

    /// A finger that lets go at the end.
    func drag(to across: Double) async throws {
      now.stage?.beginDragBack(width: 393)
      for step in 1...8 {
        now.stage?.dragBack(BackDrag(across: across * Double(step) / 8, down: 0))
        try await Task.sleep(for: .seconds(0.016))
      }
      now.stage?.endDragBack(BackDrag(across: across, down: 0), width: 393)
    }
  }
#endif
