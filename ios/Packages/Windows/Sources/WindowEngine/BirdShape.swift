import Foundation

/// A bird far off, seen from a little under and a little behind its side. It's worked out as it is, a body
/// and two wings that bend at the wrist, and then looked at, so every moment of a beat is a real one.
struct BirdShape: Sendable {
  /// Half the span, in bodies.
  var wing: Double
  /// How deep the wing is where it begins, and at its tip.
  var root: Double
  var tip: Double
  /// How far the hand sweeps back.
  var swept: Double
  /// How far up and down the wings go, in degrees.
  var beat: Double
  /// How they're held in a glide: the arm up, the hand down, in degrees.
  var held: (arm: Double, hand: Double)
  /// Feathers that stand apart at the tip.
  var fingers: Bool

  static let crow = BirdShape(
    wing: 1.25, root: 0.52, tip: 0.34, swept: 0.22, beat: 42, held: (9, 3), fingers: true)
  static let gull = BirdShape(
    wing: 1.75, root: 0.36, tip: 0.07, swept: 0.55, beat: 30, held: (20, -12), fingers: false)
  static let goose = BirdShape(
    wing: 1.25, root: 0.40, tip: 0.12, swept: 0.30, beat: 38, held: (8, 0), fingers: false)

  private struct Place {
    var ahead: Double
    var up: Double
    var out: Double
  }

  /// `turn` is how far through a beat it is and `strong` how much of it there is, down to none in a
  /// glide. `size` is the length of its body, and it flies to the right.
  func parts(turn: Double, strong: Double, size: Double) -> [[Step]] {
    let a = turn * 2 * .pi
    // The hand follows the arm, and on the way up the wing is folded a little.
    let arm = (held.arm * (1 - strong) + strong * (6 + beat * cos(a))) * .pi / 180
    let hand =
      arm + (held.hand - held.arm) * (1 - strong) * .pi / 180
      + strong * beat * 0.75 * cos(a - 1.1) * .pi / 180
    let fold = 1 - 0.26 * strong * max(0, sin(a - .pi))
    return [
      wing(-1, arm, hand, fold, size), body(size), wing(1, arm, hand, fold, size),
    ]
  }

  /// Looked at from under its side, turned a little away.
  private func seen(_ p: Place, _ size: Double) -> Point {
    let (yaw, pitch) = (0.50, 0.30)
    let across = p.ahead * cos(yaw) - p.out * sin(yaw)
    let deep = p.ahead * sin(yaw) + p.out * cos(yaw)
    return Point(across * size, -(p.up * cos(pitch) + deep * sin(pitch)) * size)
  }

  private func wing(
    _ side: Double, _ arm: Double, _ hand: Double, _ fold: Double, _ size: Double
  ) -> [Step] {
    let (inner, outer) = (wing * 0.44 * fold, wing * 0.56 * fold)
    let wrist = (out: 0.07 + inner * cos(arm), up: inner * sin(arm))
    let end = (out: wrist.out + outer * cos(hand), up: wrist.up + outer * sin(hand))
    let lead = 0.20
    func at(_ ahead: Double, _ out: Double, _ up: Double) -> Point {
      seen(Place(ahead: ahead, up: up, out: out * side), size)
    }
    let shoulder = at(lead, 0.03, 0)
    let front = at(lead + 0.10, wrist.out, wrist.up)
    let point = at(lead + 0.10 - swept, end.out, end.up)
    let back = at(
      lead + 0.10 - swept - tip, end.out - outer * 0.16 * cos(hand),
      end.up - outer * 0.16 * sin(hand))
    let behind = at(lead - root * 0.92, wrist.out, wrist.up)
    let hip = at(lead - root, 0.03, 0)
    var steps: [Step] = [
      .move(shoulder),
      .curve(
        at(lead + 0.08, wrist.out * 0.4, wrist.up * 0.45),
        at(lead + 0.12, wrist.out * 0.8, wrist.up * 0.9),
        front),
      .curve(
        at(
          lead + 0.09, wrist.out + (end.out - wrist.out) * 0.4, wrist.up + (end.up - wrist.up) * 0.4
        ),
        at(
          lead + 0.08 - swept * 0.5, wrist.out + (end.out - wrist.out) * 0.8,
          wrist.up + (end.up - wrist.up) * 0.8), point),
    ]
    if fingers {
      // Three notches between the outer feathers.
      for i in 1...3 {
        let t = Double(i) / 4
        let tipOut = end.out - outer * 0.07 * t * 2
        steps.append(
          .line(
            at(
              lead + 0.10 - swept - tip * (t - 0.16), tipOut - outer * 0.13,
              end.up - outer * 0.13 * sin(hand))))
        steps.append(.line(at(lead + 0.10 - swept - tip * (t + 0.05), tipOut, end.up)))
      }
    }
    steps += [
      .line(back),
      .curve(
        at(
          lead - root * 0.86, wrist.out + (end.out - wrist.out) * 0.5,
          wrist.up + (end.up - wrist.up) * 0.5),
        at(lead - root * 0.94, wrist.out * 1.1, wrist.up * 1.05), behind),
      .curve(
        at(lead - root * 0.94, wrist.out * 0.7, wrist.up * 0.7),
        at(lead - root * 0.98, wrist.out * 0.3, wrist.up * 0.3), hip),
      .close,
    ]
    return steps
  }

  private func body(_ size: Double) -> [Step] {
    func at(_ ahead: Double, _ up: Double) -> Point {
      seen(Place(ahead: ahead, up: up * 1.3, out: 0), size)
    }
    // From the bill over the back to the tail, and under the belly again.
    return [
      .move(at(0.62, 0.0)),
      .curve(at(0.55, 0.05), at(0.50, 0.085), at(0.43, 0.08)),
      .curve(at(0.33, 0.075), at(0.25, 0.10), at(0.10, 0.10)),
      .curve(at(-0.10, 0.10), at(-0.22, 0.05), at(-0.34, 0.03)),
      .line(at(-0.60, 0.05)), .line(at(-0.58, -0.05)),
      .curve(at(-0.30, -0.05), at(-0.15, -0.12), at(0.08, -0.12)),
      .curve(at(0.25, -0.12), at(0.35, -0.06), at(0.44, -0.05)),
      .curve(at(0.52, -0.045), at(0.56, -0.03), at(0.62, 0.0)), .close,
    ]
  }
}
