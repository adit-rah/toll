import Foundation
import Testing

@testable import TollCore

struct TransitionLogTests {
  func freshURL() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "log-\(UUID().uuidString).jsonl")
  }

  func line(_ minute: Int) -> Transition {
    Transition(
      at: date(2026, 11, 17, 22, minute), cause: .arrived, blockOn: true, changed: true, home: true,
      inWindow: true, entitled: true)
  }

  @Test func appendsAndReadsNewestFirst() {
    let log = TransitionLog(url: freshURL())
    log.append(line(1))
    log.append(line(2))
    #expect(log.read() == [line(2), line(1)])
  }

  @Test func trimKeepsTheNewest() {
    let log = TransitionLog(url: freshURL())
    for minute in 0..<(TransitionLog.maxLines % 60 + 5) { log.append(line(minute % 60)) }
    for _ in 0..<TransitionLog.maxLines { log.append(line(59)) }
    log.trim()
    #expect(log.read(limit: .max).count == TransitionLog.maxLines)
  }

  @Test func theReaderFollowsWhatIsAddedAndTrimmed() throws {
    let log = TransitionLog(url: freshURL())
    var reader = TransitionLogReader(url: log.url)
    #expect(reader.read().isEmpty)
    for minute in 1...3 {
      log.append(line(minute))
      #expect(reader.read() == log.read())
    }
    // Another process adds two between reads.
    log.append(line(4))
    log.append(line(5))
    #expect(reader.read() == log.read())
    #expect(reader.read() == log.read())

    for _ in 0..<TransitionLog.maxLines { log.append(line(6)) }
    #expect(reader.read() == log.read())
    log.trim()
    #expect(reader.read() == log.read())

    try FileManager.default.removeItem(at: log.url)
    log.append(line(7))
    #expect(reader.read() == [line(7)])
  }

  @Test func storeRoundTrips() {
    let store = DuskStore(url: freshURL())
    store.update { $0.blocks = [sleepBlock()] }
    #expect(store.load().sleepBlock == sleepBlock())
  }
}
