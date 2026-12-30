import AllPages
import Diary
import Foundation
import HealthPages
import Pages
import Promises
import SavedFiles
import Testing

@testable import Start

/// A report is pasted to someone else. Recognisable words go into every place that takes a person's own,
/// every page is opened and everything on it is tapped, and none of them may come out.
extension LifeTests {
  private static let secret = "Quillon"

  private func commands() throws -> [AppCommand] {
    let (id, word) = (UUID(), Self.secret)
    let link = try #require(URL(string: "https://example.com/\(word)"))
    let place = SavedPlace(id: id, name: word, latitude: 1, longitude: 1, meters: 100)
    let daytime = DaytimeLock(
      id: id, name: word, weekdays: [2, 3], from: TimeOfDay(9, 0), to: TimeOfDay(17, 0))
    return [
      .lock(.savePlace(place)), .lock(.saveDaytime(daytime)), .lock(.pause(.ill, until: nil)),
      .lock(.resume), .evening(.saveTask(id: id, text: word)), .friends(.invite(word)),
      .friends(.nameThem(id, word)), .friends(.keep(id, named: word)), .friends(.openLink(link)),
      .plan(.told(question: "health", answers: [word])), .plan(.forget(fact: word)),
      .own(try OwnCommand("night", word)), .answer(message: word, .no),
    ]
  }

  /// With what they type changed to the word. Deleting everything would only empty the report.
  private func inputs(_ someone: Someone) -> [PageInput] {
    someone.controls.filter { !"\($0)".contains("delete") }.map {
      if case .type(let id, _) = $0 { .type(id, Self.secret) } else { $0 }
    }
  }

  @Test func nothingOfTheirsIsInAReport() async throws {
    let someone = Someone(hour: 12)
    var dice = LifeDice(state: 1)
    let diary = Diary { [unowned someone] in MainActor.assumeIsolated { someone.now } }
    someone.diary = diary
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
      "private-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    diary.begin(in: folder, PhoneDisk())
    /// The file as it is on the disk, and not as the app reads it.
    func inFile() throws -> [String] {
      diary.waitForFile()
      let file = folder.appendingPathComponent("what-happened.txt")
      return try String(decoding: Data(contentsOf: file), as: UTF8.self).split(separator: "\n")
        .map(String.init)
    }
    await someone.launch()
    await someone.setUp(&dice)
    let host = try #require(someone.host)
    let now = host.snapshot()
    let names = now.friends.map(\.name) + now.friendsNow.friends.map(\.name)
    #expect(!names.isEmpty)
    for command in try commands() {
      let step = PageStep.send(command)
      _ = await diary.around(step, { host.snapshot() }, carry: { await host.carryOut(step) })
      diary.outside(command, nil)
    }
    #expect(host.snapshot().tasks.map(\.text).contains(Self.secret), "the words went nowhere")
    var said = Set(try inFile())
    #expect(said.contains { $0.contains("send friends.invite") })
    for page in AllPages.features.flatMap({ $0.pages }) {
      someone.open(page)
      for input in inputs(someone) {
        // What's typed goes all the way. The rest is only said, or this would take minutes.
        if case .type = input {
          await someone.act(input)
          if someone.pageID != page { someone.open(page) }
        } else {
          diary.note(.stage(.input(input, on: page)))
        }
      }
      said.formUnion(diary.said)
      // At every page, because it's cut back now and then.
      said.formUnion(try inFile())
    }
    let report = diary.report(
      StateNow(
        app: "1", iOS: "26.5", up: [], off: [], standingIn: [], files: [],
        snapshot: host.snapshot()))
    let illnesses = [
      "pregnant", "epilepsy", "bipolar", "medicine", "ill", "badly", "baby", "ramadan",
    ]
    for line in said.union(report.split(separator: "\n").map(String.init)) {
      for word in [Self.secret] + names + [now.sky.city] {
        #expect(!line.contains(word), "\(word) in: \(line)")
      }
      let words = line.split { !$0.isLetter }.map { $0.lowercased() }
      #expect(words.filter(illnesses.contains) == [], "in: \(line)")
    }
  }

  /// A new page about health is one the report doesn't name.
  @Test func pagesAboutHealthAreNotNamed() {
    let diary = Diary { .distantPast }
    for page in Health.pages {
      diary.note(.stage(.page(page)))
      diary.note(.stage(.input(.tap("some"), on: page)))
    }
    let numbers = (0..<Health.pages.count).map { 2 * $0 + 1 }
    #expect(
      diary.said
        == numbers.flatMap { ["page hidden-\($0)", "tap hidden-\($0 + 1) on hidden-\($0)"] })
  }
}
