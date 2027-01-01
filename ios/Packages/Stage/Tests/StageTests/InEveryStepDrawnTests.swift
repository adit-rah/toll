#if os(macOS)
  import Foundation
  import Pages
  import Promises
  import StandIns
  import SwiftUI
  import Testing

  @testable import Stage

  /// With Reduce Motion one page gives way to the next in four steps. Whatever happens in any of them, it
  /// ends as one whole page, and the one that was asked for.
  @MainActor @Suite struct InEveryStepDrawnTests {
    enum Step: String, CaseIterable, Sendable { case waits, begins, goes, comes }

    enum Act: String, CaseIterable, Sendable {
      case back, tab, threeTabs, lock, lockAndUndo, hour, motion, motionAndBack, awayAndBack,
        awayOverTheLock, text, finger, theWayOut

      /// The pages it may end on. The arrow of a page that isn't seen yet does nothing, and a finger may
      /// still be there when it is.
      @MainActor func ends(_ to: PageID, _ step: Step) -> [PageID] {
        switch self {
        case .back, .motionAndBack: [.tonight]
        case .tab, .threeTabs: [.settings]
        case .theWayOut: [step == .waits ? to : .tonight]
        case .finger: step == .waits ? [to, .tonight] : [.tonight]
        default: [to]
        }
      }

      @MainActor func happens(_ phone: Phone) async throws {
        let now = phone.now
        switch self {
        case .back: phone.take(.open(.tonight))
        case .tab: now.stage?.show(.settings)
        case .threeTabs:
          for tab in [Page.Tab.settings, .tonight, .settings] {
            now.stage?.show(tab)
            try await Task.sleep(for: .milliseconds(90))
          }
        case .lock: phone.turns(to: Phone.night)
        case .lockAndUndo:
          phone.turns(to: Phone.night)
          try await Task.sleep(for: .milliseconds(40))
          phone.turns(to: Phone.evening)
        case .hour: phone.turns(to: .standIn(at: TimeOfDay(8, 0), state: .open))
        case .motion: now.lessMotion = false
        case .motionAndBack:
          now.lessMotion = false
          try await Task.sleep(for: .milliseconds(20))
          phone.take(.open(.tonight))
        case .awayAndBack: try await away(phone) {}
        case .awayOverTheLock: try await away(phone) { now.moment = Phone.night }
        case .text: now.text = .accessibility5
        case .finger: try await phone.drag(to: 300)
        case .theWayOut: now.stage?.takeWayOut()
        }
      }

      @MainActor private func away(_ phone: Phone, _ meanwhile: () -> Void) async throws {
        phone.now.phase = .background
        try await Task.sleep(for: .milliseconds(60))
        meanwhile()
        phone.now.phase = .active
      }
    }

    @Test(arguments: Step.allCases, Act.allCases)
    func itEndsWhole(_ step: Step, _ act: Act) async throws {
      await Turns.take()
      defer { Turns.give() }
      for to in [PageID.list, .question] {
        let phone = Phone(at: .tonight, lessMotion: true)
        _ = try await phone.still()
        phone.take(.open(to))
        try await phone.until { step == .waits ? $0.waits : $0.passes }
        if step == .goes { try await Task.sleep(for: .milliseconds(50)) }
        if step == .comes { try await Task.sleep(for: .milliseconds(200)) }
        try await act.happens(phone)
        let (stands, whole) = (try await phone.still(), try await phone.now.whole())
        let what = "\(to.rawValue), \(phone.now.stage?.pageID.rawValue ?? "")"
        #expect(act.ends(to, step).contains(phone.now.stage?.pageID ?? to), "\(what)")
        #expect(stands.differs(from: whole) < 0.002, "\(what): \(stands.apart(from: whole))")
        phone.close()
      }
    }

    /// Black, and a page that's asked for from outside takes it away. What's under it is whole.
    @Test(arguments: Step.allCases) func blackInTheMiddle(_ step: Step) async throws {
      await Turns.take()
      defer { Turns.give() }
      let phone = Phone(at: .tonight, Phone.night, lessMotion: true)
      _ = try await phone.still()
      phone.take(.open(.question))
      try await phone.until { step == .waits ? $0.waits : $0.passes }
      phone.now.stage?.faded = true
      let black = try await phone.still()
      #expect(black.isBlack)
      phone.now.stage?.faded = false
      let (stands, whole) = (try await phone.still(), try await phone.now.whole())
      #expect(stands.differs(from: whole) < 0.002, "\(stands.apart(from: whole))")
      phone.close()
    }
  }
#endif
