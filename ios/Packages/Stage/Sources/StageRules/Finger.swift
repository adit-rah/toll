import Pages
import Promises

/// Where and when the finger last came down, and whether its tap was meant for what it met. Every tap
/// counts for the control it came down on, but for two: the second half of a double tap that has just
/// turned the page, and one on a control that slid under the finger as it came down. Times are in
/// seconds, by a clock that only goes forward. VoiceOver has no finger, and is always heard.
public struct Finger: Sendable {
  /// The arrow, the close or a tab, which send nothing to the page.
  public static let wayOut = PageInput.tap("way-out")

  private struct Down {
    var x: Double
    var y: Double
    var at: Double
  }

  private var down: Down?
  /// The last tap that was heard, where its finger came down and when it was heard.
  private var tap: (down: Down, input: PageInput)?
  private var turnedBy: (down: Down, input: PageInput)?
  private var slid: (ids: Set<String>, at: Double)?

  public init() {}

  public mutating func cameDown(x: Double, y: Double, at: Double) {
    down = Down(x: x, y: y, at: at)
  }

  /// The tap that turned the page, when the finger that's down is only the second half of it.
  public var repeats: PageInput? {
    guard let down, let (first, input) = turnedBy, isJustAfter(first.at, StageNumbers.doubleTap)
    else { return nil }
    let (across, along) = (down.x - first.x, down.y - first.y)
    let near = StageNumbers.doubleTapStrays
    return across * across + along * along <= near * near ? input : nil
  }

  /// Whether it has been down for as long as makes a − or + go on by itself.
  public func isHolding(at now: Double) -> Bool {
    down.map { now - $0.at >= StageNumbers.heldFirst } ?? false
  }

  /// Whether a tap on this control was meant for it.
  public func means(_ input: PageInput) -> Bool {
    if repeats != nil { return false }
    let id = Controls.id(of: input)
    guard let id, let slid, slid.ids.contains(id), id != tap.flatMap({ Controls.id(of: $0.input) })
    else { return true }
    return !isJustAfter(slid.at, StageNumbers.slidUnder)
  }

  public mutating func tapped(_ input: PageInput, at now: Double) {
    tap = down.map { (Down(x: $0.x, y: $0.y, at: now), input) }
  }

  /// Another page is on show, or this one starts over.
  public mutating func turnedThePage() { (turnedBy, slid) = (tap, nil) }

  /// The page stayed, and these are new on it or have another place.
  public mutating func slid(_ ids: Set<String>, at now: Double) {
    if !ids.isEmpty { slid = (ids, now) }
  }

  private func isJustAfter(_ moment: Double, _ seconds: Double) -> Bool {
    down.map { (0...seconds).contains($0.at - moment) } ?? false
  }
}
