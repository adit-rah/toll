// Only where the tests and the day are part of the app.
#if canImport(DayPages)
  import Pages
  import Promises
  import Testing

  @MainActor @Suite struct ReachTests {
    /// Set up, eight days later, then every button and row two taps deep from each tab.
    @Test func theTestsAndTheDayCanBeOpened() async {
      let someone = Someone()
      var dice = LifeDice(state: 1)
      await someone.launch()
      await someone.setUp(&dice)
      for _ in 0..<8 {
        someone.wait(till: 12)
        await someone.front()
      }
      var seen: Set<String> = []
      for tab in [Page.Tab.tonight, .sleep, .friends] {
        someone.show(tab)
        let firsts = someone.controls
        for first in firsts {
          someone.show(tab)
          someone.show(tab)
          await someone.act(first)
          seen.insert(someone.pageID.rawValue)
          for second in someone.controls {
            let back = someone.pageID
            await someone.act(second)
            seen.insert(someone.pageID.rawValue)
            someone.open(back)
          }
        }
      }
      #expect(seen.contains("tests") || seen.contains("test-invitation"))
      #expect(seen.contains("where-today-went"))
    }
  }
#endif
