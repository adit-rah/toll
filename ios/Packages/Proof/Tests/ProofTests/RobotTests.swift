import Pages
import Promises
import StandIns
import Testing

@testable import Proof

/// One feature walked alone, as its own tests do it.
struct RobotTests {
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

  /// Tapping the answer that's already chosen changes nothing, and that's right.
  @Test func theChosenAnswerIsntTapped() {
    let some = ["a", "b"].map { Choice($0, $0.said) }
    func taps(many: Bool) -> [PageInput] {
      let part = Part.choices(id: "c", some, chosen: ["a"], many: many)
      return Page(PageID("p"), .list, parts: [part]).taps(at: .distantPast)
    }
    #expect(taps(many: false) == [.choose("c", "b")])
    #expect(taps(many: true) == [.choose("c", "a"), .choose("c", "b")])
  }

  @Test func itFindsEachFaultOnce() {
    let robot = Robot(Bad.self, at: Moments.of(People.losesTrack), nights: [])
    #expect(robot.opens == [PageID("elsewhere")])
    let found = robot.faults
    func has(_ start: String, _ what: String) -> Bool {
      found.contains { $0.hasPrefix(start) && $0.contains(what) }
    }
    #expect(has("a-way-out-on-every-page: trap", "no cross"))
    #expect(has("every-button-leads-somewhere: start", "nothing happens on tap"))
    #expect(has("control-ids-are-unique-on-a-page: start", "two things answer to one name"))
    // Only behind a yes, and only a fault at night.
    #expect(has("night-no-switches: asks", "a switch"))
    #expect(Set(found.map { $0.prefix { $0 != "," } }).count == found.count)
  }
}

extension String {
  fileprivate var said: Phrase { Phrase(self) }
}
