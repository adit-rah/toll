import Promises
import ScreenCheck
import StandIns
import Testing

/// The robot finds what it's for, on a small feature with one of each fault.
@Suite struct RobotTests {
  enum Bad: Feature {
    static let pages = [PageID("start"), PageID("trap"), PageID("asks")]
    struct State: Equatable { var on = false }

    static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

    static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
      switch id.rawValue {
      case "trap": Page(id, .whole)
      case "asks": Page(id, .list, wayOut: .back, parts: state.on ? [toggle] : [])
      default:
        Page(
          id, .list, wayOut: .close,
          parts: [.button(PageButton("dead", "Dead".said)), .button(PageButton("same", "A".said))],
          main: PageButton("go", "Go".said, .main),
          others: [PageButton("same", "B".said), PageButton("ask", "Ask".said)])
      }
    }

    static let toggle = Part.rows([Row("s", "S".said, end: .toggle(false))])

    static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
      -> [PageStep]
    {
      switch input {
      case .tap("go"): return [.go(PageID("trap"))]
      case .tap("same"): return [.go(PageID("elsewhere"))]
      case .tap("ask"): return [.ask(.health)]
      case .answered(.health, true):
        state.on = true
        return [.go(PageID("asks"))]
      case .toggle: return [.back]
      default: return []
      }
    }
  }

  @Test func itFindsEachFaultOnce() {
    let robot = Robot(Bad.self, at: Moments.of(People.losesTrack))
    let found = robot.faults.map { $0.prefix { $0 != "(" } }.sorted()
    #expect(robot.opens == [PageID("elsewhere")])
    #expect(found.contains { $0.hasPrefix("trap: no way out") })
    #expect(found.contains { $0.hasPrefix("start: nothing happens on tap") })
    #expect(found.contains { $0.hasPrefix("start: two things answer to one name") })
    // Only behind a yes, and only a fault at night.
    #expect(found.contains { $0.hasPrefix("asks: at night, has a switch") })
  }
}

extension String {
  fileprivate var said: Phrase { Phrase(self) }
}
