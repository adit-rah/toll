import Foundation
import Promises
import Testing
import Words

@testable import LockedPages

@Suite struct LockedAppScreenTests {
  func screen(
    _ now: Snapshot?, app: String? = "Loop", isLarge: Bool = false
  ) -> LockedAppScreen {
    .of(
      now?.lock, app: app, at: now?.now ?? .distantPast, isLarge: isLarge
    ) { _ in "7:00 am" }
  }

  @Test func aUsualNight() {
    let screen = screen(night())
    #expect(screen.title == "Loop is locked")
    #expect(screen.detail == "It unlocks at 7:00 am.\nPhone calls still work.")
    #expect(screen.main.words == "Keep it locked")
    #expect(screen.second?.words == "Unlock my apps")
    #expect(screen.menu.map(\.words) == ["It’s urgent", "I need 5 minutes", "I can’t sleep"])
    #expect(self.screen(night(), isLarge: true).detail == "It unlocks at 7:00 am.")
  }

  @Test func whenNothingCanBeReadItSaysOnlyWhatIsAlwaysTrue() {
    for app in [nil, "", "Loop"] {
      let screen = screen(nil, app: app)
      #expect(screen.title == (app == "Loop" ? "Loop is locked" : "This app is locked"))
      #expect(screen.detail == "Phone calls still work.")
      #expect(screen.second == .unlock)
      #expect(screen.menu.contains(.urgent))
    }
  }

  @Test func itNeverGivesATimeThatHasPassed() {
    let late = [
      night(after: 30_000), night(.overdue(since: .distantPast)), night(noSpan: true),
      night(apps: 0), night(.due), night(.open), night(.waiting(opens: night().now)),
      night(.broken(.filesUnusable)), night(.unlocked(.urgent, locksAgain: night().now)),
    ]
    for now in late { #expect(!screen(now).detail.contains("7:00")) }
  }

  @Test func everyScreenHasAWayToUnlock() {
    let nights = LockedFlowTests.shut.map(Optional.some) + [nil]
    for screen in nights.map({ screen($0) }) {
      #expect(screen.main == .unlock || screen.second == .unlock || screen.second == .imUp)
      #expect(screen.second != .unlock || screen.menu.first == .urgent)
      #expect(screen.menu.count <= 3)
    }
  }

  @Test func onlyWhatWorksIsInTheMenu() {
    #expect(!screen(night(left: 0)).menu.contains(.fiveMinutes))
    #expect(screen(night(.locked(Locked(since: .distantPast, morning: true)))).second == .imUp)
    #expect(!screen(afternoon()).menu.contains(.cantSleep))
  }

  /// Whoever hears the tap knows only the place in the menu, and starts a 5-minute unlock for the second.
  /// So nothing else may stand there unless the lock would refuse it.
  @Test func everyChoiceKeepsItsPlace() {
    #expect(screen(night(left: 0)).menu == [.urgent, .cantSleep])
    let nights = LockedFlowTests.shut.map(Optional.some) + [nil, night(left: 0), afternoon()]
    for now in nights {
      let menu = screen(now).menu
      #expect(menu.isEmpty || menu.first == .urgent)
      if menu.count > 1, menu[1] != .fiveMinutes { #expect(now?.lock.unlocksLeft == 0) }
    }
  }

  /// The screen keeps its own copy of these, because the program that draws it can't load the words.
  @Test func theWordsMatchTheRestOfTheApp() {
    let shared = SharedWords()
    #expect(LockedAppScreen.Button.keepLocked.words == shared.keepItLocked.text)
    #expect(LockedAppScreen.Button.unlock.words == shared.unlockMyApps.text)
    #expect(LockedAppScreen.Button.urgent.words == shared.itsUrgent.text)
    #expect(LockedAppScreen.Button.cantSleep.words == shared.iCantSleep.text)
    #expect(LockedAppScreen.Button.imUp.words == LockedWords().imUp.text)
  }

  @Test func theWordsKeepToTheRules() {
    #expect(WordCheck.findings(in: LockedAppWords.self).isEmpty)
  }
}

private struct LockedAppWords: WordBook {
  init(name: AppName) {}

  var lines: [Line] {
    let tests = LockedAppScreenTests()
    let screens = (LockedFlowTests.shut.map(Optional.some) + [nil]).flatMap {
      [tests.screen($0), tests.screen($0, isLarge: true)]
    }
    return screens.flatMap { screen in
      [Line(Phrase(screen.title), .headline)]
        + screen.detail.split(separator: "\n").map { Line(Phrase(String($0)), .text) }
    } + LockedAppScreen.Button.allCases.map { Line(Phrase($0.words), .button) }
  }
}
