#if os(macOS)
  import AppKit
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Testing

  @testable import Stage

  @MainActor @Suite(.serialized) struct ProbeTests {
    private func bar(_ drawing: Drawing) -> [SIMD3<Double>] {
      drawing.colors.enumerated().filter { (196..<209).contains($0.offset / drawing.wide) }.map(\.element)
    }
    private func apart(_ one: [SIMD3<Double>], _ two: [SIMD3<Double>]) -> Double {
      zip(one, two).map { let a = $0 - $1; return abs(a.x) + abs(a.y) + abs(a.z) }.reduce(0, +)
    }

    @Test(arguments: [true, false]) func fromWhenATabAnswers(less: Bool) async throws {
      var said: [String] = []
      for wait in [20, 60, 100, 140, 180, 220, 260, 300, 350, 400, 500] {
        for _ in 0..<2 {
          let phone = Phone(at: .closes, lessMotion: less)
          let old = bar(try await phone.still())
          let began = ContinuousClock.now
          phone.click(CGPoint(x: 196, y: 400))
          try await Task.sleep(for: .milliseconds(wait))
          let now = bar(try phone.drawn())
          let at = Int((ContinuousClock.now - began) / .milliseconds(1))
          let state = phone.state
          phone.click(CGPoint(x: 333, y: 805))
          _ = try await phone.still()
          let heard = phone.now.stage?.pageID == .settings
          let there = Phone(at: .tonight, lessMotion: less)
          let new = bar(try await there.still())
          let seen = Int(100 * (1 - apart(now, new) / max(0.001, apart(old, new))))
          said.append("\(at)\(state) \(seen)% \(heard ? "yes" : "NO")")
          phone.close()
          there.close()
        }
      }
      Issue.record("less \(less): \(said.joined(separator: "; "))")
    }
  }

  extension Phone {
    func click(_ point: CGPoint) {
      for kind in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = NSEvent.mouseEvent(
          with: kind, location: CGPoint(x: point.x, y: view.bounds.height - point.y),
          modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
          windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
          pressure: 1)
        if let event { window.sendEvent(event) }
      }
    }
    var state: String { now.stage.map { $0.shown.waits ? "w" : $0.shown.passes ? "p" : "" } ?? "" }
  }
#endif
