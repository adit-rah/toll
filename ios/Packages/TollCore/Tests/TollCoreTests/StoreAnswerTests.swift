import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// P-4: the purchase sheet says what happened. A purchase the App Store never gave isn't a payment
/// problem; the activity log keeps StoreKit's words for testers.
struct StoreAnswerTests {
  func freshURL() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "store-\(UUID().uuidString).jsonl")
  }

  func note(_ minute: Int, _ stage: StoreProblem.Stage = .lookup, _ detail: String? = nil)
    -> StoreNote
  {
    StoreNote(
      at: date(2026, 12, 2, 21, minute), problem: StoreProblem(stage: stage, detail: detail))
  }

  func transition(_ minute: Int) -> Transition {
    Transition(
      at: date(2026, 12, 2, 21, minute), cause: .foreground, blockOn: false, changed: false,
      home: true, inWindow: false, entitled: true)
  }

  @Test func onlyARefusedPurchaseIsAboutPayment() {
    let unanswered = StoreProblem.Stage.allCases.filter { StoreProblem(stage: $0).unanswered }
    #expect(unanswered == [.lookup, .network])
    #expect(!Copy.Purchase.unansweredBody.contains("payment"))
    #expect(Copy.Purchase.failedBody.contains("payment"))
  }

  /// #202: after an unverified transaction the app can't know whether the person was charged.
  @Test func anUnverifiedPurchaseNeverSaysNothingWasCharged() {
    let unconfirmed = StoreProblem.Stage.allCases.filter { StoreProblem(stage: $0).unconfirmed }
    #expect(unconfirmed == [.verification])
    #expect(!StoreProblem(stage: .verification).unanswered)
    #expect(!Copy.Purchase.unconfirmedBody.contains("Nothing was charged"))
    #expect(!Copy.Purchase.unconfirmedBody.contains("payment"))
    #expect(Copy.Purchase.unconfirmedBody.contains("restore"))
  }

  /// #201: only an answer from the App Store can say there's no purchase.
  @Test func aRestoreSaysNoneFoundOnlyWhenTheAppStoreAnswered() {
    let offline = StoreSync.failed(StoreProblem(stage: .restore, detail: "offline"))
    #expect(RestoreOutcome(found: false, sync: .answered) == .nothingFound)
    #expect(RestoreOutcome(found: false, sync: offline) == .unanswered)
    #expect(RestoreOutcome(found: false, sync: .cancelled) == .cancelled)
    for sync in [StoreSync.answered, .cancelled, offline] {
      #expect(RestoreOutcome(found: true, sync: sync) == .restored, "the phone's own purchase")
    }
    #expect(!Copy.Purchase.restoreUnansweredBody.contains("charged"), "a restore never charges")
  }

  @Test func theLogInterleavesNewestFirst() {
    let lines = ActivityLine.merged(
      [transition(30), transition(20), transition(10)], [note(25), note(10), note(5)])
    #expect(lines.map(\.at) == [30, 25, 20, 10, 10, 5].map { date(2026, 12, 2, 21, $0) })
    #expect(lines[3] == .store(note(10)), "a note before a transition at the same instant")
    #expect(ActivityLine.merged([], []).isEmpty)
  }

  @Test func aLineQuotesStoreKitOrSaysNothingCameBack() {
    let london = calendar("Europe/London")
    let empty = Copy.Settings.line(note(14), in: london)
    #expect(empty.hasSuffix("App Store lookup · no product returned"))
    let refused = Copy.Settings.line(
      .store(note(15, .purchase, "The operation couldn't be completed.")), in: london)
    #expect(refused.hasSuffix("App Store purchase · The operation couldn't be completed."))
  }

  @Test func theStoreLogKeepsTheLatestNewestFirst() {
    let log = StoreLog(url: freshURL())
    #expect(log.read().isEmpty)
    log.append(note(1))
    log.append(note(2, .restore, "offline"))
    #expect(log.read() == [note(2, .restore, "offline"), note(1)])
    for minute in 3..<(StoreLog.maxLines + 10) { log.append(note(minute % 60)) }
    let kept = log.read()
    #expect(kept.count == StoreLog.maxLines)
    #expect(kept.first == note((StoreLog.maxLines + 9) % 60))
  }

  @Test func aLaterBuildsStageReadsAsAPurchaseProblem() throws {
    let url = freshURL()
    let line = #"{"at":"2026-12-02T21:00:00Z","stage":"refund","detail":"x"}"# + "\n"
    try Data((line + "not json\n").utf8).write(to: url)
    let notes = StoreLog(url: url).read()
    #expect(notes.map(\.problem) == [StoreProblem(stage: .purchase, detail: "x")])
  }

  /// Each answer has its page, on the purchase sheet and over Welcome alike (D122, D133).
  @Test func eachAnswerHasItsPage() {
    #expect(PurchasePage(PurchaseOutcome.purchased) == .purchased)
    #expect(PurchasePage(PurchaseOutcome.cancelled) == nil)
    #expect(PurchasePage(PurchaseOutcome.pending) == .pending)
    #expect(PurchasePage(.problem(StoreProblem(stage: .lookup))) == .unanswered)
    #expect(PurchasePage(.problem(StoreProblem(stage: .network))) == .unanswered)
    #expect(PurchasePage(.problem(StoreProblem(stage: .purchase))) == .failed)
    #expect(PurchasePage(.problem(StoreProblem(stage: .verification))) == .unconfirmed)
    #expect(PurchasePage(RestoreOutcome.restored) == .purchased)
    #expect(PurchasePage(RestoreOutcome.nothingFound) == .nothingToRestore)
    #expect(PurchasePage(RestoreOutcome.unanswered) == .restoreUnanswered)
    #expect(PurchasePage(RestoreOutcome.cancelled) == nil)
  }

  /// D133: Welcome's "Buy it now" goes on to setup only when bought or closed; a purchase that
  /// waits, failed, got no answer or couldn't be confirmed is said first.
  @Test func welcomeSaysEveryPurchaseThatDidntGoThrough() {
    #expect(PurchasePage.welcome(.purchased) == nil)
    #expect(PurchasePage.welcome(.cancelled) == nil)
    #expect(PurchasePage.welcome(.pending) == .pending)
    for stage in [StoreProblem.Stage.lookup, .network, .purchase, .verification] {
      #expect(PurchasePage.welcome(.problem(StoreProblem(stage: stage))) != nil)
    }
  }

  /// D157: the success haptic plays only for a purchase or a restore the App Store confirmed:
  /// never Ask to Buy waiting, a closed sheet, a refusal, no answer, an unverified transaction, or
  /// "No purchase found".
  @Test func successOnlyWhenConfirmed() {
    #expect(PurchaseOutcome.purchased.succeeded)
    #expect(!PurchaseOutcome.pending.succeeded)
    #expect(!PurchaseOutcome.cancelled.succeeded)
    for stage in StoreProblem.Stage.allCases {
      #expect(!PurchaseOutcome.problem(StoreProblem(stage: stage)).succeeded, "\(stage)")
    }
    #expect(RestoreOutcome(found: true, sync: .answered).succeeded)
    #expect(RestoreOutcome(found: true, sync: .failed(StoreProblem(stage: .restore))).succeeded)
    #expect(!RestoreOutcome(found: false, sync: .answered).succeeded)
    #expect(!RestoreOutcome(found: false, sync: .cancelled).succeeded)
    #expect(!RestoreOutcome(found: false, sync: .failed(StoreProblem(stage: .restore))).succeeded)
  }
}
