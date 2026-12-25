import Foundation

/// Rain and snow are hundreds of small shapes of one color, many times a second. Drawn as one shape
/// for each strength they look the same and cost a few strokes.
public enum Batches {
  /// Runs of one width become one path for each color and strength. Shapes of one color can be
  /// drawn in any order, and so can specks too small to matter where two cross. Everything else is
  /// left as it is, where it is.
  public static func joined(_ elements: [Element]) -> [Element] {
    var out: [Element] = []
    var start = 0
    while start < elements.count {
      var end = start + 1
      while end < elements.count, same(elements[start], elements[end]) { end += 1 }
      let run = elements[start..<end]
      out += run.count < Tuning.worthJoining ? Array(run) : byColor(run).flatMap(byStrength)
      start = end
    }
    return out
  }

  private static func same(_ a: Element, _ b: Element) -> Bool {
    guard case .solid(let tint) = a.paint, case .solid(let other) = b.paint else { return false }
    return (tint == other || speck(a) && speck(b)) && a.stroke == b.stroke && a.role == b.role
      && plain(a) && plain(b)
  }

  private static func speck(_ e: Element) -> Bool {
    let bounds = e.outline.bounds
    return min(bounds.width, bounds.height) <= Tuning.speck
  }

  private static func byColor(_ run: ArraySlice<Element>) -> [ArraySlice<Element>] {
    var order: [Paint] = []
    var found: [Paint: [Element]] = [:]
    for element in run {
      if found[element.paint] == nil { order.append(element.paint) }
      found[element.paint, default: []].append(element)
    }
    return order.map { ArraySlice(found[$0] ?? []) }
  }

  private static func plain(_ e: Element) -> Bool {
    // A box with square or wholly round ends, which is all a path is made of here.
    if case .rect(let box, let corner) = e.outline, corner != 0, corner * 2 < box.height - 0.01 {
      return false
    }
    return e.clip == nil && e.hole == nil && e.fadeRight == nil && !e.replaces
  }

  private static func square(_ box: Box) -> [Step] {
    [
      .move(Point(box.x, box.y)), .line(Point(box.maxX, box.y)),
      .line(Point(box.maxX, box.maxY)), .line(Point(box.x, box.maxY)), .close,
    ]
  }

  /// A short line with round ends.
  private static func capsule(_ box: Box) -> [Step] {
    let r = min(box.height, box.width) / 2
    let h = r * 0.5523
    let (left, right) = (box.x + r, box.maxX - r)
    let middle = box.y + r
    return [
      .move(Point(left, box.y)), .line(Point(right, box.y)),
      .curve(Point(right + h, box.y), Point(box.maxX, middle - h), Point(box.maxX, middle)),
      .curve(Point(box.maxX, middle + h), Point(right + h, box.maxY), Point(right, box.maxY)),
      .line(Point(left, box.maxY)),
      .curve(Point(left - h, box.maxY), Point(box.x, middle + h), Point(box.x, middle)),
      .curve(Point(box.x, middle - h), Point(left - h, box.y), Point(left, box.y)), .close,
    ]
  }

  private static func byStrength(_ run: ArraySlice<Element>) -> [Element] {
    var steps: [Int: [Step]] = [:]
    for element in run {
      let strength = max(1, Int((element.opacity / Tuning.strengthStep).rounded()))
      switch element.outline {
      case .path(let path): steps[strength, default: []] += path
      case .ellipse(let box):
        steps[strength, default: []] += Land.circle(
          Point(box.midX, box.midY), rx: box.width / 2, ry: box.height / 2)
      case .rect(let box, let corner):
        steps[strength, default: []] += corner == 0 ? square(box) : capsule(box)
      }
    }
    return steps.sorted { $0.key < $1.key }.map { strength, path in
      var joined = run[run.startIndex]
      joined.outline = .path(path)
      joined.opacity = min(1, Double(strength) * Tuning.strengthStep)
      return joined
    }
  }
}
