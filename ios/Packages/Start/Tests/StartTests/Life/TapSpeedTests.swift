import Foundation
import Pages
import Promises
import StageRules
import Testing

@testable import Start

/// What one tap cost, on an iPhone where each slow thing takes its time.
struct TapCost {
  let name: String
  /// Until the page says what the tap did.
  var milliseconds = 0.0
  var looks = 0
  var counts: [Pace.Call: Int] = [:]

  var line: String {
    func count(_ call: Pace.Call) -> Int { counts[call] ?? 0 }
    return "| \(name) | \(Int(milliseconds)) | \(looks) | \(count(.save) + count(.lockSave)) | "
      + "\(count(.lockWait)) | \(count(.screenTime)) | \(count(.shield)) |"
  }
}

extension Someone {
  func cost(of input: PageInput, _ name: String) async -> TapCost {
    var cost = TapCost(name: name)
    iPhone.startCounting()
    let looks = host.looks
    iPhone.setPace(.asOnAnIPhone)
    let took = await ContinuousClock().measure { await act(input) }
    iPhone.setPace(.atOnce)
    cost.milliseconds =
      Double(took.components.seconds) * 1000
      + Double(took.components.attoseconds) / 1e15
    cost.looks = host.looks - looks
    cost.counts = iPhone.pace.withLock { $0.counts }
    return cost
  }
}

@MainActor @Suite struct TapSpeedTests {
  /// Prints what each tap costs, in setup and after it. It takes minutes, so it's only for whoever asks.
  @Test(.enabled(if: ProcessInfo.processInfo.environment["TAPS"] != nil)) func table() async {
    print("| tap | ms | looks | saves | lock waits | Screen Time | shields |")
    let new = Someone()
    new.quiet = .seconds(60)
    await new.launch()
    for input in Someone.wholeSetup {
      let name = "\(new.pageID.rawValue): \(input)"
      print(await new.cost(of: input, name).line)
    }
    for tap in TryTap.ordinary {
      let someone = Someone()
      someone.quiet = .seconds(60)
      await someone.setUpAtOnce()
      guard Journey(Someone.features, at: PageID(tap.page), someone.host.snapshot()) != nil else {
        Issue.record("no page \(tap.page)")
        continue
      }
      someone.open(PageID(tap.page))
      for input in tap.inputs.dropLast() { await someone.act(input) }
      guard let last = tap.inputs.last else { continue }
      #expect(
        someone.pageID.rawValue == tap.page && someone.controls.contains { $0.id == last.id },
        "\(tap) \(someone.controls)")
      print(await someone.cost(of: last, tap.description).line)
    }
  }
}

extension PageInput {
  var id: String {
    switch self {
    case .tap(let id), .toggle(let id, _), .choose(let id, _), .step(let id, _), .time(let id, _),
      .type(let id, _), .move(let id, _), .day(let id, _):
      id
    default: ""
    }
  }
}
