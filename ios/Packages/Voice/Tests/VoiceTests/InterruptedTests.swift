import CantSleepPages
import Foundation
import Testing

@testable import Voice

@MainActor @Suite struct InterruptedTests {
  let given = SpeakerTests()
  var mouth: PretendMouth { given.mouth }
  var time: PretendTime { given.time }

  /// Playing, with something else about to take the speaker.
  private func speaker(after seconds: TimeInterval, alarm: Date? = nil) async throws -> Speaker {
    let speaker = given.speaker(alarm: alarm)
    speaker.carryOut(try given.command(.play))
    await time.pass(seconds)
    return speaker
  }

  @Test func afterAShortOneItGoesOnSoftlyFromTheNextWord() async throws {
    let speaker = try await speaker(after: 95)
    speaker.interrupted()
    #expect(!mouth.isOpen)
    // The page goes on offering "Stop".
    #expect(given.playing(speaker))
    await time.pass(30)
    #expect(mouth.said.count == 10)
    speaker.resumed(mayGoOn: true)
    await time.pass(1)
    #expect(mouth.said.count == 11)
    #expect(mouth.said.last?.loudness == Sound.firstLoudness)
    await time.pass(3600)
    #expect(Set(mouth.said.map(\.word)).count == mouth.said.count)
  }

  @Test(arguments: [true, false]) func afterALongOneItStaysQuietAndPlayGoesOn(_ told: Bool)
    async throws
  {
    let start = time.now
    let speaker = try await speaker(after: 95)
    speaker.interrupted()
    await time.pass(VoiceNumbers.shortBreak)
    #expect(!given.playing(speaker))
    if told { speaker.resumed(mayGoOn: true) }
    await time.pass(100)
    #expect(mouth.said.count == 10)
    #expect(!given.playing(speaker))
    speaker.carryOut(try given.command(.play))
    await time.pass(3600)
    #expect(mouth.said.count > 10)
    #expect(mouth.said.allSatisfy { $0.at < start.addingTimeInterval(VoiceNumbers.playsFor) })
    #expect(!mouth.isOpen)
  }

  @Test func aPauseNeverMakesItTalkLater() async throws {
    let end = time.now.addingTimeInterval(VoiceNumbers.playsFor)
    let speaker = try await speaker(after: 300)
    speaker.interrupted()
    await time.pass(50)
    speaker.resumed(mayGoOn: true)
    await time.pass(3600)
    #expect(mouth.said.allSatisfy { $0.at < end })
    #expect(mouth.said.last.map { $0.at >= end.addingTimeInterval(-10) } == true)
    #expect(!given.playing(speaker))
  }

  /// Taken out during a call, or gone by the end of it without a word from iPhone.
  @Test(arguments: [true, false]) func withTheHeadphonesGoneItNeverGoesOn(_ told: Bool)
    async throws
  {
    mouth.isAloud = false
    let speaker = try await speaker(after: 25)
    speaker.interrupted()
    mouth.isAloud = true
    if told { speaker.hush() }
    speaker.resumed(mayGoOn: true)
    try await expectQuiet(speaker)
    #expect(!mouth.isOpen)
  }

  @Test(arguments: [true, false]) func itStaysQuietWhenTheyOrIPhoneSaySo(_ stopped: Bool)
    async throws
  {
    let speaker = try await speaker(after: 25)
    speaker.interrupted()
    if stopped { speaker.carryOut(try given.command(.stop)) }
    speaker.resumed(mayGoOn: stopped)
    try await expectQuiet(speaker)
  }

  /// The alarm takes the speaker too, and can be over in seconds.
  @Test func itNeverGoesOnAfterTheAlarm() async throws {
    let speaker = try await speaker(after: 25, alarm: time.now.addingTimeInterval(60))
    speaker.interrupted()
    await time.pass(40)
    speaker.resumed(mayGoOn: true)
    try await expectQuiet(speaker)
  }

  private func expectQuiet(_ speaker: Speaker) async throws {
    let said = mouth.said.count
    await time.pass(3600)
    #expect(mouth.said.count == said)
    #expect(!given.playing(speaker))
  }
}
