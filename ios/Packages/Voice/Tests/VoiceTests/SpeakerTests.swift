import CantSleepPages
import Foundation
import Promises
import Testing

@testable import Voice

@MainActor final class PretendMouth: Mouth {
  var said: [(word: String, loudness: Float, at: Date)] = []
  var isOpen = false
  var mayOpen = true
  var isAloud = true
  var opened = 0
  /// A word that never finishes until `close`.
  var sticks = false
  private var stuck: CheckedContinuation<Void, Never>?
  var now: () -> Date = { .distantPast }

  func open() -> Bool {
    guard mayOpen else { return false }
    isOpen = true
    opened += 1
    return true
  }

  func say(_ word: String, loudness: Float) async {
    #expect(isOpen, "a word with the speaker given up")
    said.append((word, loudness, now()))
    if sticks { await withCheckedContinuation { stuck = $0 } }
  }

  func close() { pause() }

  func pause() {
    isOpen = false
    stuck?.resume()
    stuck = nil
  }
}

/// Time that passes only when a test says so.
@MainActor final class PretendTime {
  var now = Date(timeIntervalSince1970: 1_790_000_000)
  private var waiting: [(due: Date, wake: CheckedContinuation<Void, Never>)] = []

  func sleep(_ seconds: TimeInterval) async {
    await withCheckedContinuation { waiting.append((now.addingTimeInterval(seconds), $0)) }
  }

  func pass(_ seconds: TimeInterval) async {
    let end = now.addingTimeInterval(seconds)
    await settle()
    while let next = waiting.enumerated().min(by: { $0.element.due < $1.element.due }),
      next.element.due <= end
    {
      now = next.element.due
      waiting.remove(at: next.offset)
      next.element.wake.resume()
      await settle()
    }
    now = end
  }

  private func settle() async {
    for _ in 0..<20 { await Task.yield() }
  }
}

@MainActor struct SpeakerTests {
  let mouth = PretendMouth()
  let time = PretendTime()

  func speaker(alarm: Date? = nil) -> Speaker {
    mouth.now = { [time] in time.now }
    var rolled: UInt64 = 1
    return Speaker(
      mouth, calendar: { Calendar(identifier: .gregorian) }, now: { [time] in time.now },
      sleep: { [time] in await time.sleep($0) }, alarm: { _ in alarm },
      random: {
        rolled = rolled &* 6_364_136_223_846_793_005 &+ 1
        return rolled
      })
  }

  func command(_ command: VoiceCommand) throws -> OwnCommand {
    try OwnCommand(VoiceCommand.part, command)
  }

  func playing(_ speaker: Speaker) -> Bool {
    var own = OwnState()
    speaker.write(into: &own)
    return own[.listening].map { !$0.isOver(at: time.now) } ?? false
  }

  @Test func saysOneThingEveryTenSecondsAndStopsAfterTenMinutes() async throws {
    let speaker = speaker()
    let start = time.now
    speaker.carryOut(try command(.play))
    #expect(playing(speaker))
    await time.pass(3600)
    #expect(mouth.said.count == 60)
    #expect(Set(mouth.said.map(\.word)).count == 60)
    #expect(mouth.said.allSatisfy { $0.at < start.addingTimeInterval(VoiceNumbers.playsFor) })
    #expect(!mouth.isOpen)
    #expect(!playing(speaker))
  }

  @Test func startsSoftlyAndNeverGoesAboveThePhonesVolume() async throws {
    let speaker = speaker()
    speaker.carryOut(try command(.play))
    await time.pass(600)
    #expect(mouth.said.first?.loudness == Sound.firstLoudness)
    #expect(zip(mouth.said, mouth.said.dropFirst()).allSatisfy { $0.loudness <= $1.loudness })
    #expect(mouth.said.allSatisfy { $0.loudness <= Sound.fullLoudness })
  }

  /// "Delete everything". Whoever is told of a topic keeps it, so nobody is.
  @Test func onceForgottenItIsQuietAndTellsNobody() async throws {
    let speaker = speaker()
    speaker.carryOut(try command(.name(.trains)))
    speaker.carryOut(try command(.play))
    await time.pass(25)
    var told = 0
    speaker.changed = { told += 1 }
    speaker.forget()
    let said = mouth.said.count
    await time.pass(3600)
    #expect(!mouth.isOpen && mouth.said.count == said && told == 0)
    #expect(speaker.topic == .house && speaker.listening == nil)
  }

  /// "Stop", and what the phone reports when headphones are taken out.
  @Test(arguments: [true, false]) func onceStoppedItStaysStopped(_ tapped: Bool) async throws {
    let speaker = speaker()
    speaker.carryOut(try command(.play))
    await time.pass(25)
    if tapped { speaker.carryOut(try command(.stop)) } else { speaker.hush() }
    #expect(!mouth.isOpen)
    #expect(!playing(speaker))
    let said = mouth.said.count
    await time.pass(3600)
    #expect(mouth.said.count == said)
    #expect(mouth.opened == 1)
  }

  @Test func playingAgainHasItsOwnTenMinutesAndNothingTwice() async throws {
    let speaker = speaker()
    speaker.carryOut(try command(.play))
    await time.pass(95)
    speaker.carryOut(try command(.stop))
    speaker.carryOut(try command(.play))
    // The first start's limit passes, and doesn't cut this one short.
    await time.pass(3600)
    #expect(mouth.said.count == 70)
    #expect(Set(mouth.said.map(\.word)).count == 70)
  }

  @Test func playTappedTwiceStartsOnce() async throws {
    let speaker = speaker()
    speaker.carryOut(try command(.play))
    speaker.carryOut(try command(.play))
    await time.pass(600)
    #expect(mouth.opened == 1)
    #expect(mouth.said.count == 60)
  }

  @Test func aWordThatNeverFinishesIsStillOverAtTenMinutes() async throws {
    mouth.sticks = true
    let speaker = speaker()
    speaker.carryOut(try command(.play))
    await time.pass(VoiceNumbers.playsFor)
    #expect(!mouth.isOpen)
    #expect(mouth.said.count == 1)
  }

  @Test func itIsQuietBeforeTheAlarm() async throws {
    let alarm = time.now.addingTimeInterval(120)
    let speaker = speaker(alarm: alarm)
    speaker.carryOut(try command(.play))
    await time.pass(3600)
    #expect(!mouth.said.isEmpty)
    #expect(mouth.said.allSatisfy { $0.at < alarm.addingTimeInterval(-Sound.quietBeforeAlarm) })
    #expect(!mouth.isOpen)
  }

  @Test(arguments: [true, false]) func whenItCannotStartNoPageOffersStop(_ ringing: Bool)
    async throws
  {
    mouth.mayOpen = ringing
    let speaker = speaker(alarm: ringing ? time.now.addingTimeInterval(-5) : nil)
    speaker.carryOut(try command(.play))
    await time.pass(60)
    #expect(mouth.said.isEmpty)
    #expect(!playing(speaker))
    var own = OwnState()
    speaker.write(into: &own)
    #expect(own[.listening] != nil)
  }

  @Test func theChosenWordsAreKeptAndAnotherPartsCommandIsLeft() async throws {
    let speaker = speaker()
    #expect(speaker.carryOut(try command(.name(.trains))))
    #expect(try !speaker.carryOut(OwnCommand("leaving", VoiceCommand.play)))
    speaker.carryOut(try command(.play))
    await time.pass(30)
    #expect(mouth.said.allSatisfy { Things.of(.trains).contains($0.word) })
    var own = OwnState()
    speaker.write(into: &own)
    #expect(own.voiceTopic == .trains)
  }

  @Test func thePhonesBestEnglishVoiceElseThePlainOne() {
    func voice(_ id: String, _ language: String, _ quality: VoiceOnPhone.Quality, odd: Bool = false)
      -> VoiceOnPhone
    {
      VoiceOnPhone(id: id, language: language, quality: quality, isOdd: odd)
    }
    let all = [
      voice("plain", "en-GB", .plain), voice("us", "en-US", .enhanced),
      voice("gb", "en-GB", .enhanced), voice("fr", "fr-FR", .premium),
      voice("joke", "en-GB", .premium, odd: true),
    ]
    #expect(VoiceOnPhone.best(of: all, theirs: "en-GB") == "gb")
    #expect(VoiceOnPhone.best(of: all, theirs: "en-US") == "us")
    #expect(VoiceOnPhone.best(of: all + [voice("au", "en-AU", .premium)], theirs: "en-GB") == "au")
    #expect(VoiceOnPhone.best(of: [all[0], all[3], all[4]], theirs: "en-GB") == nil)
  }
}
