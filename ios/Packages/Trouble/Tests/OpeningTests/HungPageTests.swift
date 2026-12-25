import Foundation
import Synchronization
import Testing

@testable import Opening
@testable import OpeningOnPhone

private let now = Date(timeIntervalSince1970: 1_798_140_000)

/// The page's own thread, which can hang.
private final class PageThread: SerialExecutor {
  private let jobs = Mutex<[UnownedJob]>([])
  private let there = DispatchSemaphore(value: 0)
  init() { Thread { [self] in while true { runNext() } }.start() }
  private func runNext() {
    there.wait()
    jobs.withLock { $0.removeFirst() }.runSynchronously(on: asUnownedSerialExecutor())
  }
  func enqueue(_ job: consuming ExecutorJob) {
    let job = UnownedJob(job)
    jobs.withLock { $0.append(job) }
    there.signal()
  }
}

private actor DrawnPage {
  private let thread = PageThread()
  nonisolated var unownedExecutor: UnownedSerialExecutor { thread.asUnownedSerialExecutor() }

  /// What the app does once its first page is drawn, 50 times as fast.
  func stays(_ watch: OpeningWatch) async { await watch.watchThread(speed: 50) }
  func hang(until end: DispatchSemaphore) { end.wait() }
}

/// The note as one run of the app writes it. An app that was ended writes nothing more.
private final class RunOfTheApp: NoteKeeping {
  private let note: Mutex<Data?>
  private let isEnded = Mutex(false)
  init(_ note: Data?) { self.note = Mutex(note) }
  func read() -> Data? { note.withLock { $0 } }
  func write(_ new: Data) { if !isEnded.withLock({ $0 }) { note.withLock { $0 = new } } }
  func end() -> Data? {
    isEnded.withLock { $0 = true }
    return read()
  }
}

@Suite struct HungPageTests {
  /// Opened, its first page drawn, and ended while its thread is stuck. Gives the note that's left.
  private func hangs(after note: Data?) async -> Data? {
    let run = RunOfTheApp(note)
    let watch = OpeningWatch(run, build: "42")
    #expect(!watch.isBare)
    watch.seen(at: now)
    let (page, end) = (DrawnPage(), DispatchSemaphore(value: 0))
    let hung = Task { await page.hang(until: end) }
    let staying = Task { await page.stays(watch) }
    // Five times as long as a page that works needs.
    try? await Task.sleep(for: .seconds(0.5))
    let left = run.end()
    end.signal()
    staying.cancel()
    _ = await (hung.value, staying.value)
    return left
  }

  @Test func twoPagesThatHungMakeTheThirdOpeningBare() async {
    let first = await hangs(after: nil)
    let second = await hangs(after: first)
    let third = OpeningWatch(RunOfTheApp(second), build: "42")
    #expect(third.isBare && third.failed == 2)
  }

  @Test func aPageWithAFreeThreadHasStayed() async {
    var note = await hangs(after: nil)
    let run = RunOfTheApp(note)
    let watch = OpeningWatch(run, build: "42")
    watch.seen(at: now)
    await DrawnPage().stays(watch)
    note = run.end()
    let next = OpeningWatch(RunOfTheApp(note), build: "42")
    #expect(next.failed == 0 && !next.isBare)
  }

  /// A thread that comes up for air now and then isn't free.
  @Test func onlyAnswersInARowCount() {
    var beats = ThreadBeats()
    let needed = Int(OpeningWatch.stays / ThreadBeats.every)
    for _ in 0..<5 {
      for _ in 1..<needed {
        let isThere = beats.answered(after: ThreadBeats.every)
        #expect(!isThere)
      }
      let late = beats.answered(after: ThreadBeats.every + ThreadBeats.mayBeLate + 0.1)
      #expect(!late)
    }
    for _ in 1..<needed { _ = beats.answered(after: ThreadBeats.every + 0.1) }
    let isThere = beats.answered(after: ThreadBeats.every)
    #expect(isThere)
  }
}
