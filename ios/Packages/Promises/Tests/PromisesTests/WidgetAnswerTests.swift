import Foundation
import Promises
import Testing

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func answer(_ status: LockStatus) -> WidgetAnswer? {
  WidgetAnswer(status, from: now, trueUntil: now.addingTimeInterval(60), zone: "Europe/Paris")
}

/// The lock writes it and the widget reads it in another program, so it has to come back as it went.
@Test func theWidgetsAnswerComesBackAsItWasWritten() throws {
  let written = try #require(
    answer(LockStatus(.due, span: nil, apps: 6, unlocksLeft: 3, version: 1)))
  let read = try JSONDecoder().decode(WidgetAnswer.self, from: JSONEncoder().encode(written))
  #expect(read == written)
  #expect(read.form == WidgetAnswer.form)
}

/// Nothing someone typed, nothing about health and nobody else goes into the file, whatever the
/// writer hands over. The rest is as it was.
@Test func theWidgetsAnswerHoldsNothingPrivate() throws {
  let friend = UUID()
  let lock = UUID()
  let status = LockStatus(
    .paused(.ill, until: now), span: nil, apps: 6, unlocksLeft: 2, version: 4,
    tonight: .turnIn(with: friend), daytime: [DaytimeOn(id: lock, name: "Study", until: now)],
    waiting: .pause(.ill, until: now), hasNoTimerToLock: true)
  let written = try #require(answer(status))
  let text = String(decoding: try JSONEncoder().encode(written), as: UTF8.self)
  #expect(!text.contains("ill") && !text.contains("Study") && !text.contains(friend.uuidString))
  #expect(
    written.status
      == LockStatus(
        .paused(.chosen, until: now), span: nil, apps: 6, unlocksLeft: 2, version: 4,
        tonight: .turnIn(with: WidgetAnswer.someFriend),
        daytime: [DaytimeOn(id: lock, name: "", until: now)], waiting: .pause(.chosen, until: now),
        hasNoTimerToLock: true))
}

@Test func thereIsNoAnswerThatSaysSomeoneIsAway() {
  #expect(answer(LockStatus(.away, span: nil, apps: 6, unlocksLeft: 3, version: 1)) == nil)
}
