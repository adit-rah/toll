import Foundation
import Promises
import Testing

/// The lock writes it and the widget reads it in another program, so it has to come back as it went.
@Test func theWidgetsAnswerComesBackAsItWasWritten() throws {
  let answer = WidgetAnswer(
    LockStatus(.due, span: nil, apps: 6, unlocksLeft: 3, version: 1),
    trueUntil: Date(timeIntervalSince1970: 1_800_000_000))
  let read = try JSONDecoder().decode(WidgetAnswer.self, from: JSONEncoder().encode(answer))
  #expect(read == answer)
  #expect(read.form == WidgetAnswer.form)
}
