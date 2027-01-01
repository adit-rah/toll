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
      phone.take(.open(.settings))
      try await phone.until { $0.waits }
      _ = try phone.picture()
      try #require(phone.now.stage?.shown.waits == true)
      phone.tap(CGPoint(x: 60, y: 805))
      _ = try await phone.still()
      #expect(phone.now.stage?.pageID == .tonight)
      phone.close()
    }

    /// A tap anywhere closes some pages, also where the tabs are on the next page. The second half of a
    /// double tap isn't meant for them.
    @Test(arguments: [false, true], [60, 150, 250])
    func aDoubleTapThatClosesAPageOpensNoTab(less: Bool, apart: Int) async throws {
      // A Mac with much to do may take longer between the two, and then it was no double tap.
      for _ in 0..<20 {
        let phone = Phone(at: .tonight, lessMotion: less)
        _ = try await phone.still()
        phone.take(.open(.closes))
        _ = try await phone.still()
        let began = ContinuousClock.now
        phone.tap(Self.settings)
        try await Task.sleep(for: .milliseconds(apart))
        #expect(phone.now.stage?.pageID == .tonight, "the first tap didn't close it")
        phone.tap(Self.settings)
        let took = (ContinuousClock.now - began) / .seconds(1)
        _ = try await phone.still()
        let ends = phone.now.stage?.pageID
        phone.close()
        if took > StageNumbers.doubleTap { continue }
        #expect(ends == .tonight, "after \(took)")
        return
      }
      Issue.record("never two taps that close to each other")
    }

    /// One that's meant for the tab: somewhere else on the screen, or not as soon.
    @Test(arguments: [false, true], [(196.0, 200), (196, 300), (333, 330)])
    func aTabTappedAfterClosingAPageAnswers(less: Bool, _ first: (x: Double, apart: Int))
      async throws
    {
      let phone = Phone(at: .tonight, lessMotion: less)
      _ = try await phone.still()
      phone.take(.open(.closes))
      _ = try await phone.still()
      phone.tap(CGPoint(x: first.x, y: first.x == Self.settings.x ? Self.settings.y : 400))
      try await Task.sleep(for: .milliseconds(first.apart))
      // Nobody means a tab that isn't there yet. A busy Mac takes longer than a phone until it is.
      try await phone.until { !$0.waits && $0.coming == nil }
      while phone.now.stage?.turning.hasTurned == false {
        try await Task.sleep(for: .milliseconds(1))
      }
      _ = try phone.picture()
      phone.tap(Self.settings)
      _ = try await phone.still()
      #expect(phone.now.stage?.pageID == .settings)
      phone.close()
    }

    /// From one tab to another and on, and from Undo, which stands over the tabs.
    @Test(arguments: [false, true]) func aTabRightAfterAnotherTapAnswers(less: Bool) async throws {
      let phone = Phone(at: .tonight, lessMotion: less)
      _ = try await phone.still()
      phone.tap(Self.settings)
      try await Task.sleep(for: .milliseconds(100))
      phone.tap(CGPoint(x: 60, y: 805))
      _ = try await phone.still()
      #expect(phone.now.stage?.pageID == .tonight)
      phone.take(.night)
      _ = try await phone.still()
      let now = ProcessInfo.processInfo.systemUptime
      phone.now.stage?.cameDown(CGPoint(x: 333, y: 750), at: now)
      phone.now.stage?.send(.tap("undo"), from: .tonight)
      phone.take(.evening)
      try await Task.sleep(for: .milliseconds(200))
      phone.tap(Self.settings)
      _ = try await phone.still()
      #expect(phone.now.stage?.pageID == .settings)
      phone.close()
    }

    /// VoiceOver finds the page that's leaving until it goes, and its arrow mustn't lead back from the next.
    @Test func theArrowOfThePageThatLeavesDoesNothing() async throws {
      let phone = Phone(at: .tonight, lessMotion: true)
      _ = try await phone.still()
      for page in [PageID.list, .question] {
        phone.take(.open(page))
        _ = try await phone.still()
      }
      phone.now.stage?.takeWayOut()
      try await phone.until { $0.waits }
      phone.now.stage?.takeWayOut()
      _ = try await phone.still()
      #expect(phone.now.stage?.pageID == .list)
      phone.now.stage?.takeWayOut()
      _ = try await phone.still()
      #expect(phone.now.stage?.pageID == .tonight)
      phone.close()
    }

    /// One page, never none and never both, and tabs only with a page that has them.
    @Test(arguments: [(PageID.tonight, PageID.settings), (.tonight, .list), (.list, .tonight)])
    func voiceOverAlwaysHasOnePage(_ pages: (PageID, PageID)) async throws {
      for less in [false, true] {
        let phone = Phone(at: pages.0, lessMotion: less)
        _ = try await phone.still()
        let names = [pages.0.rawValue, pages.1.rawValue]
        try #require(phone.heard().contains(names[0]), "\(phone.heard())")
        phone.take(.open(pages.1))
        var wrong: [String] = []
        let clock = ContinuousClock()
        let began = clock.now
        while clock.now - began < .seconds(0.8) {
          let heard = phone.heard()
          let found = names.filter(heard.contains)
          let tabs = heard.contains("Settings")
          if found.count != 1 || tabs != (found != [PageID.list.rawValue]) {
            let at = Int((clock.now - began) / .milliseconds(1))
            let waits = phone.now.stage?.shown.waits == true
            wrong.append("\(at)\(waits ? " waits" : ""): \(found)\(tabs ? " and tabs" : "")")
          }
          try await Task.sleep(for: .milliseconds(3))
        }
        #expect(wrong.isEmpty, "less motion \(less): \(wrong.prefix(12))")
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
