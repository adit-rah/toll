import AllPages
import Foundation
import Promises
import SetupPages
import StageRules
import Testing

/// Setup left before "Start", from each page that keeps its place, and what the rest of the app says
/// and does until it's finished.
@MainActor @Suite struct HeldSetupTests {
  private static let paused = ["is paused.", "Paused", "turn it back on"]

  /// A new iPhone, at "Here's your plan" with times typed and apps chosen.
  private func atThePlan() async -> Someone {
    let someone = Someone()
    await someone.launch()
    for tap in ["begin", "type", "use", "answered", "choose", "choose"] { await someone.tap(tap) }
    #expect(someone.pageID.rawValue == "setup-plan")
    #expect(someone.status.state == .paused(.chosen, until: nil))
    return someone
  }

  @Test func noPageSaysTheyPausedIt() async {
    let someone = await atThePlan()
    await someone.launch()
    let now = someone.host.snapshot()
    for feature in AllPages.features {
      for id in feature.pages where !Setup.pages.contains(id) {
        let page = Journey(AllPages.list, at: id, now)?.page(now)
        let shown = (page?.shown ?? []).joined(separator: "\n")
        for words in Self.paused { #expect(!shown.contains(words), "\(id.rawValue): \(words)") }
        #expect(page?.taps(at: now.now).contains(.tap("on")) != true, "\(id.rawValue)")
      }
    }
  }

  @Test(arguments: ["tonight", "pause", "paused-open"])
  func oneButtonFinishesIt(_ page: String) async {
    let someone = await atThePlan()
    await someone.launch()
    someone.open(PageID(page))
    #expect(someone.page?.shown.contains("Setup isn’t finished") == true)
    #expect(someone.page?.shown.contains("Nothing locks yet") == true)
    await someone.tap("setup")
    #expect(someone.pageID.rawValue == "setup-plan")
    await someone.tap("start")
    #expect(someone.status.state == .open && someone.status.span != nil)
    await someone.launch()
    #expect(someone.pageID == .tonight)
  }

  /// Being ill asks nothing of a lock that hasn't started, and never starts it.
  @Test func beingIllDoesntStartIt() async {
    let someone = await atThePlan()
    someone.open(PageID("ill"))
    await someone.tap("keep-locking")
    #expect(someone.status.state == .paused(.chosen, until: nil))
  }

  /// A pause they do choose, once the lock runs, is still theirs.
  @Test func theirOwnPauseIsStillSaid() async {
    let someone = await atThePlan()
    await someone.tap("start")
    someone.open(PageID("pause"))
    await someone.act(.choose("pause", "open"))
    await someone.launch()
    #expect(someone.pageID == .tonight)
    #expect(someone.page?.shown.contains("Until you turn it back on.") == true)
  }

  /// Left after so many taps, then apps and times chosen from Tonight.
  @Test(arguments: [0, 2, 3, 4])
  func aLockChosenElsewhereEndsSetup(_ taps: Int) async {
    let someone = Someone()
    await someone.launch()
    for tap in ["begin", "type", "use", "answered"].prefix(taps) { await someone.tap(tap) }
    someone.open(.tonight)
    if someone.controls.contains(.tap("access")) { await someone.tap("access") }
    await someone.tap("apps")
    await someone.tap("times")
    await someone.tap("save")
    #expect(someone.status.state == .open && someone.status.span != nil)
    let usual = someone.host.snapshot().usual
    await someone.launch()
    // Whoever began and hasn't said what keeps them up is asked once more, beside the lock they have.
    #expect(someone.pageID == ([2, 3].contains(taps) ? .setup : .tonight))
    if someone.pageID == .setup { await someone.tap("begin") }
    await someone.launch()
    #expect(someone.pageID == .tonight)
    #expect(someone.status.state == .open && someone.host.snapshot().usual == usual)
  }
}
