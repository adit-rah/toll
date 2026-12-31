#if os(macOS)
  import Foundation
  import Pages
  import Promises
  import StageRules
  import StandIns
  import SwiftUI
  import Testing

  @testable import Stage

  /// A finger drags a page back while the clock, the lock or another page changes it. Let go, it's one
  /// whole page, and the one the stage says it is.
  @MainActor @Suite struct FingerDrawnTests {
    enum Meanwhile: String, CaseIterable, Sendable {
      case lock, unlock, hour, nothing
      @MainActor var moments: (Snapshot, Snapshot) {
        switch self {
        case .lock: (Phone.evening, Phone.night)
        case .unlock: (Phone.night, Snapshot.standIn(at: TimeOfDay(8, 0), state: .open))
        case .hour:
          (Snapshot.standIn(at: TimeOfDay(11, 59)), Snapshot.standIn(at: TimeOfDay(12, 1)))
        case .nothing: (Phone.evening, Phone.evening)
        }
      }
    }

    private func wait(_ seconds: Double) async throws {
      try await Task.sleep(for: .seconds(seconds))
    }

    /// In whole points. First drawn between two pixels, the page that's uncovered keeps its words one pixel
    /// to the left once it's there.
    private func drag(_ phone: Phone, to across: Double) async throws {
      for step in 1...8 {
        phone.now.stage?.dragBack(BackDrag(across: (across * Double(step) / 8).rounded(), down: 0))
        try await wait(0.016)
      }
    }

    /// `arrived` is how long the page has been on its way in when the finger takes it.
    @Test(arguments: Meanwhile.allCases, [0.05, 0.15, 1.5])
    func thePageUnderAFingerEndsWhole(_ meanwhile: Meanwhile, arrived: Double) async throws {
      for lets in [40.0, 250] {
        for asksTheHost in [false, true] {
          let (first, then) = meanwhile.moments
          let phone = Phone(at: .tonight, first)
          try await Phone.rest()
          phone.take(.open(PageID("list")))
          try await wait(arrived)
          let stage = try #require(phone.now.stage)
          stage.beginDragBack(width: 393)
          try await drag(phone, to: 150)
          // By the clock of the page itself, or because the app says that something changed.
          phone.now.moment = then
          if asksTheHost { phone.now.revision += 1 } else { stage.refresh() }
          try await drag(phone, to: lets)
          stage.endDragBack(BackDrag(across: lets, down: 0), width: 393)
          try await isWhole(phone, then, "\(meanwhile) \(arrived) let go at \(lets) \(asksTheHost)")
        }
      }
    }

    /// Let go half-way and taken again, once and twice, at once and later.
    @Test(arguments: [0.1, 0.2, 0.4]) func takenAgainItEndsWhole(after: Double) async throws {
      for times in [1, 2] {
        let phone = Phone()
        try await Phone.rest()
        phone.take(.open(PageID("list")))
        try await wait(after)
        let stage = try #require(phone.now.stage)
        for _ in 0..<times {
          stage.beginDragBack(width: 393)
          try await drag(phone, to: 60)
          stage.endDragBack(BackDrag(across: 60, down: 0), width: 393)
          try await wait(after)
        }
        stage.beginDragBack(width: 393)
        try await drag(phone, to: 300)
        stage.endDragBack(BackDrag(across: 300, down: 0), width: 393)
        try await isWhole(phone, Phone.evening, "taken again after \(after), \(times)")
        #expect(stage.pageID == .tonight)
      }
    }

    /// A tab tapped as Undo brings the evening back.
    @Test(arguments: [0.0, 0.1, 0.3]) func aTabDuringUndo(after: Double) async throws {
      let phone = Phone()
      try await Phone.rest()
      let stage = try #require(phone.now.stage)
      phone.turns(to: Phone.night)
      try await wait(0.4)
      phone.turns(to: Phone.evening)
      try await wait(after)
      stage.show(.settings)
      try await isWhole(phone, Phone.evening, "a tab \(after) s after Undo")
      #expect(stage.pageID == .settings)
    }

    private func isWhole(_ phone: Phone, _ moment: Snapshot, _ what: String) async throws {
      // The light may be on its way for a while.
      try await wait(8)
      let stage = try #require(phone.now.stage)
      let fresh = Phone(at: stage.pageID, moment)
      try await Phone.rest()
      let (ends, first) = (try phone.drawn(), try fresh.drawn())
      let other = try #require(fresh.now.stage)
      #expect(
        ends.differs(from: first) < 0.002,
        """
        \(what): \(stage.pageID.rawValue), at \(ends.apart(from: first))
        \(stage.sky) \(stage.stand) \(stage.drag)
        \(other.sky) \(other.stand) \(other.drag)
        """)
      #expect(!stage.draggingBack && stage.shown.sheets.count == 1, "\(what)")
      phone.close()
      fresh.close()
    }
  }
#endif
