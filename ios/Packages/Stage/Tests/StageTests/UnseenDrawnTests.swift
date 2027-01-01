#if os(macOS)
  import AppKit
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Testing

  @testable import Stage

  /// With Reduce Motion the next page waits unseen for a moment. Nobody can touch what they don't see, and
  /// VoiceOver always has a page.
  @MainActor @Suite(.serialized) struct UnseenDrawnTests {
    /// Where Settings is among the tabs.
    private static let settings = CGPoint(x: 333, y: 805)

    @Test func aTapReachesATabThatsSeen() async throws {
      let phone = Phone(at: .tonight, lessMotion: true)
      _ = try await phone.still()
      phone.tap(Self.settings)
      _ = try await phone.still()
      #expect(phone.now.stage?.pageID == .settings)
      phone.close()
    }

    /// The page before has no tabs, and the finger comes down where they'll be.
    @Test(arguments: [PageID.question, .list])
    func aTapDoesntReachTheTabsOfAnUnseenPage(from: PageID) async throws {
      let phone = Phone(at: from, lessMotion: true)
      _ = try await phone.still()
      phone.take(.open(.tonight))
      try await phone.until { $0.waits }
      _ = try phone.picture()
      try #require(phone.now.stage?.shown.waits == true)
      phone.tap(Self.settings)
      _ = try await phone.still()
      #expect(phone.now.stage?.pageID == .tonight)
      phone.close()
    }

    /// The same click, at the same moment, on tabs that stay where they are.
    @Test func aTapReachesTheTabsThatStay() async throws {
      let phone = Phone(at: .tonight, lessMotion: true)
      _ = try await phone.still()
      let friends = CGPoint(x: 245, y: 805)
      phone.take(.open(.settings))
      try await phone.until { $0.waits }
      _ = try phone.picture()
      try #require(phone.now.stage?.shown.waits == true)
      phone.tap(friends)
      #expect(
        phone.now.stage?.journey?.tab == .friends,
        "\(String(describing: phone.now.stage?.journey?.tab))")
      phone.close()
    }

    /// A tap anywhere closes a question, also where the tabs are on the next page. The second half of a
    /// double tap isn't meant for them.
    @Test(arguments: [false, true], [60, 150, 250])
    func aDoubleTapThatClosesAPageOpensNoTab(less: Bool, apart: Int) async throws {
      let phone = Phone(at: .tonight, lessMotion: less)
      _ = try await phone.still()
      phone.take(.open(.closes))
      _ = try await phone.still()
      phone.tap(Self.settings)
      try await Task.sleep(for: .milliseconds(apart))
      #expect(phone.now.stage?.pageID == .tonight, "the first tap didn't close it")
      phone.tap(Self.settings)
      _ = try await phone.still()
      #expect(phone.now.stage?.pageID == .tonight)
      phone.close()
    }

    @Test(arguments: [(PageID.tonight, PageID.settings), (.tonight, .list), (.list, .tonight)])
    func voiceOverAlwaysHasAPage(_ pages: (PageID, PageID)) async throws {
      for less in [false, true] {
        let phone = Phone(at: pages.0, lessMotion: less)
        _ = try await phone.still()
        let names = [pages.0.rawValue, pages.1.rawValue]
        try #require(phone.heard().contains(names[0]), "\(phone.heard())")
        phone.take(.open(pages.1))
        var said: [String] = []
        let clock = ContinuousClock()
        let began = clock.now
        while clock.now - began < .seconds(0.8) {
          let heard = phone.heard()
          if names.allSatisfy({ !heard.contains($0) }) {
            let waits = phone.now.stage?.shown.waits == true
            said.append("\(Int((clock.now - began) / .milliseconds(1)))\(waits ? " waits" : "")")
          }
          try await Task.sleep(for: .milliseconds(3))
        }
        #expect(
          said.isEmpty, "less motion \(less), no page at \(said.prefix(20)), of \(phone.heard())")
        phone.close()
      }
    }

    /// From what's asked for until the page before begins to go, whatever keeps it from being measured.
    @Test(arguments: [PageID.tonight, .settings, .list, .question, .other], [false, true])
    func itsNeverLongUnseen(_ to: PageID, keepsChanging: Bool) async throws {
      let phone = Phone(at: to == .other ? .list : .other, lessMotion: true)
      _ = try await phone.still()
      let began = ContinuousClock.now
      phone.take(.open(to))
      try await phone.until { $0.waits }
      var step = 0.0
      while phone.now.stage?.shown.waits == true {
        if keepsChanging {
          step += 1
          phone.now.stage?.sky.scrolled = step
        }
        try await Task.sleep(for: .milliseconds(4))
      }
      let took = (ContinuousClock.now - began) / .seconds(1)
      #expect(took < (keepsChanging ? 1.3 : 0.25), "\(to.rawValue) unseen for \(took)")
      _ = try await phone.still()
      phone.close()
    }

    /// From the tap on a tab, in the middle of a change, until nothing of the page before is under way.
    @Test func aTabInTheMiddleIsntHeldUp() async throws {
      var took: [Double] = []
      for _ in 0..<5 {
        let phone = Phone(at: .tonight, lessMotion: true)
        _ = try await phone.still()
        phone.now.stage?.show(.settings)
        try await phone.until { $0.passes }
        let began = ContinuousClock.now
        phone.now.stage?.show(.tonight)
        try await phone.until { $0.waits }
        took.append((ContinuousClock.now - began) / .seconds(1))
        _ = try await phone.still()
        #expect(phone.now.stage?.pageID == .tonight)
        phone.close()
      }
      #expect(try #require(took.min()) < 0.5, "\(took)")
    }
  }

  extension Phone {
    /// A finger comes down and is lifted there, measured from the top.
    func tap(_ point: CGPoint) {
      // Only an iPhone tells the stage by itself.
      now.stage?.cameDown(point, at: ProcessInfo.processInfo.systemUptime)
      for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = NSEvent.mouseEvent(
          with: kind, location: CGPoint(x: point.x, y: view.bounds.height - point.y),
          modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
          windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
          pressure: 1)
        if let event { window.sendEvent(event) }
      }
    }

    struct NeverCame: Error {}

    func until(_ isSo: (Shown) -> Bool) async throws {
      let ends = ContinuousClock.now + .seconds(5)
      while ContinuousClock.now < ends {
        if let shown = now.stage?.shown, isSo(shown) { return }
        try await Task.sleep(for: .milliseconds(1))
      }
      throw NeverCame()
    }

    /// All that VoiceOver finds.
    func heard() -> [String] {
      func words(_ one: Any) -> [String] {
        guard let one = one as? NSObject else { return ["not an object: \(type(of: one))"] }
        func ask(_ what: String) -> Any? {
          let asks = NSSelectorFromString(what)
          return one.responds(to: asks) ? one.perform(asks)?.takeUnretainedValue() : nil
        }
        let own = [ask("accessibilityLabel"), ask("accessibilityValue")].compactMap {
          $0 as? String
        }
        return own + (ask("accessibilityChildren") as? [Any] ?? []).flatMap(words)
      }
      let spoken = NSAccessibility.Attribute(rawValue: "AXEnhancedUserInterface")
      NSApp.accessibilitySetValue(true, forAttribute: spoken)
      return words(view)
    }
  }
#endif
