/// Where and when the finger last came down, and whether its tap was meant for what it met. Every tap
/// counts for the control it came down on, but for two: the second half of a double tap that has just
/// turned the page, and one on a control that slid under the finger as it came down. Times are in
/// seconds, by a clock that only goes forward. VoiceOver has no finger, and is always heard.
public struct Finger: Sendable {
  private struct Down {
    var x: Double
    var y: Double
    var at: Double
  }

  private var down: Down?
  /// The last tap that was heard: where its finger came down, when it was heard, and the control's id.
  private var tap: (down: Down, id: String?)?
  private var turnedBy: Down?
  private var slid: (ids: Set<String>, at: Double)?

  public init() {}

  public mutating func cameDown(x: Double, y: Double, at: Double) {
    down = Down(x: x, y: y, at: at)
  }

  /// Nil is the way out, or anything else with no id.
  public func means(_ id: String?) -> Bool {
    guard let down else { return true }
    if let turnedBy, isJustAfter(turnedBy.at, StageNumbers.doubleTap) {
      let (across, along) = (down.x - turnedBy.x, down.y - turnedBy.y)
      let near = StageNumbers.doubleTapStrays
      if across * across + along * along <= near * near { return false }
    }
    guard let id, let slid, slid.ids.contains(id), id != tap?.id else { return true }
    return !isJustAfter(slid.at, StageNumbers.slidUnder)
  }

  public mutating func tapped(_ id: String?, at now: Double) {
    tap = down.map { (Down(x: $0.x, y: $0.y, at: now), id) }
  }

  /// Another page is on show, or this one starts over.
  public mutating func turnedThePage() { (turnedBy, slid) = (tap?.down, nil) }

  /// The page stayed, and these are new on it or have another place.
  public mutating func slid(_ ids: Set<String>, at now: Double) {
    if !ids.isEmpty { slid = (ids, now) }
  }

  private func isJustAfter(_ moment: Double, _ seconds: Double) -> Bool {
    down.map { (0...seconds).contains($0.at - moment) } ?? false
  }
}
