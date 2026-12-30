import Promises
import Testing

@testable import StageRules

@Suite struct FingerTests {
  /// A finger that tapped at (100, 700), heard at 10 seconds.
  private func tapped(_ id: String = "next") -> Finger {
    var finger = Finger()
    finger.cameDown(x: 100, y: 700, at: 9.9)
    finger.tapped(.tap(id), at: 10)
    return finger
  }

  /// Whether a tap with its finger down there and then is heard on the page that came with the last.
  private func hears(_ id: String = "next", x: Double = 100, y: Double = 700, at: Double) -> Bool {
    var finger = tapped()
    finger.turnedThePage()
    finger.cameDown(x: x, y: y, at: at)
    return finger.means(.tap(id))
  }

  @Test func onlyTheSecondHalfOfADoubleTapIsLeftOut() {
    #expect(!hears(at: 10.1) && !hears(x: 120, y: 720, at: 10.29))
    // Another place, or later: it was meant for what it met, though the page has only just come.
    #expect(hears(x: 131, at: 10.1) && hears(x: 125, y: 725, at: 10.1) && hears(at: 10.31))
    // The arrow too, or two taps on it would go back two pages.
    #expect(!hears("way-out", at: 10.2) && hears("way-out", x: 30, y: 60, at: 10.2))
  }

  /// It's told, also where there's nothing under it, so every one of them is counted.
  @Test func theSecondHalfIsKnownAsTheFingerComesDown() {
    var finger = tapped("next")
    finger.turnedThePage()
    finger.cameDown(x: 100, y: 700, at: 10.1)
    #expect(finger.repeats == .tap("next"))
    finger.cameDown(x: 100, y: 700, at: 10.5)
    #expect(finger.repeats == nil)
  }

  @Test func onAPageThatStaysADoubleTapIsTwoTaps() {
    var finger = tapped("plus")
    finger.cameDown(x: 100, y: 700, at: 10.05)
    #expect(finger.means(.tap("plus")))
  }

  @Test func aControlThatSlidUnderTheFingerIsNotTheOneMeant() {
    var finger = tapped("a")
    finger.slid(["b", "c"], at: 10.1)
    finger.cameDown(x: 100, y: 700, at: 10.2)
    #expect(!finger.means(.tap("b")) && finger.means(.tap("d")))
    finger.cameDown(x: 100, y: 700, at: 10.36)
    #expect(finger.means(.tap("b")))
  }

  /// It came down on it before it moved.
  @Test func aFingerAlreadyDownIsHeard() {
    var finger = Finger()
    finger.cameDown(x: 0, y: 0, at: 9.95)
    finger.slid(["b"], at: 10)
    #expect(finger.means(.tap("b")))
  }

  /// Turned off, a line may move, or a sentence may come over it. Off, on, off is still off.
  @Test func theControlTappedLastIsHeardWhereverItWent() {
    var finger = tapped("a")
    finger.slid(["a", "b"], at: 10.01)
    finger.cameDown(x: 100, y: 700, at: 10.1)
    #expect(finger.means(.tap("a")) && !finger.means(.tap("b")))
  }

  @Test func aPageThatHasTurnedHasNothingThatSlid() {
    var finger = tapped()
    finger.slid(["b"], at: 10)
    finger.turnedThePage()
    finger.cameDown(x: 300, y: 100, at: 10.1)
    #expect(finger.means(.tap("b")))
  }

  /// VoiceOver, a keyboard and Voice Control touch nothing.
  @Test func withNoFingerEverythingIsHeard() {
    var finger = Finger()
    finger.tapped(.tap("next"), at: 10)
    finger.turnedThePage()
    finger.slid(["b"], at: 10)
    #expect(finger.means(.tap("next")) && finger.means(.tap("b")))
    finger = tapped()
    finger.turnedThePage()
    // The last finger came down before all this.
    #expect(finger.means(.tap("next")))
  }
}
