import Foundation
import Promises
import QuestionPages
import SavedFiles
import Testing

@testable import Start
@testable import StartKeepers

/// "Delete everything", and a page that's drawn while it's under way.
@MainActor struct ForgottenTwiceTests {
  @Test func anAnswerThatIsReadAgainMeanwhileIsGoneAfterwards() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let keeper = KeptTimesKeeper(PartContext(kept: folder))
    keeper.carryOut(try OwnCommand("keptTimes", "coffee 840 1380"))
    let phone = PretendStart(
      Phone(),
      onDelete: { _ in
        // The files are still there, and a page asks once more.
        await MainActor.run {
          var own = OwnState()
          keeper.write(into: &own)
          #expect(own[OwnKey<[String]>("keptTimes")] != nil)
        }
        try? FileManager.default.removeItem(at: folder)
      })
    let host = AppHost(
      Starter(phone), phone: Silently(), keepers: [keeper], sky: .toronto,
      clock: { .distantPast }, calendar: { .current })
    await host.refresh()
    _ = await host.carryOut(.send(.lock(.deleteEverything)))
    #expect(host.snapshot().own[OwnKey<[String]>("keptTimes")] == nil)
  }
}
