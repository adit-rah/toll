@testable import WindowEngine

/// Whether a point is inside a shape, as a fill would decide it.
func covers(_ element: Element, _ p: Point) -> Bool {
  if element.holes.contains(where: {
    p.x >= $0.x && p.x <= $0.maxX && p.y >= $0.y && p.y <= $0.maxY
  }) {
    return false
  }
  if let clip = element.clip, !(p.x >= clip.x && p.x <= clip.maxX && p.y >= clip.y) { return false }
  var winding = 0
  for (a, b) in element.outline.edges() where (a.y <= p.y) != (b.y <= p.y) {
    if a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x) > p.x { winding += b.y > a.y ? 1 : -1 }
  }
  return winding != 0
}

/// Where the light is in a picture, if it has one.
func lightBox(_ picture: Picture) -> Box? {
  picture.below.first { $0.role == .light }?.outline.bounds
}

/// How much of the light can be seen: the points of its face with no solid land in front.
func lightShowing(_ picture: Picture) -> Int {
  let all = picture.elements(at: 0)
  guard let at = all.firstIndex(where: { $0.role == .light }) else { return 0 }
  let light = all[at].outline.bounds
  let inFront = all[(at + 1)...]
    .filter { $0.role == .land && $0.opacity >= 1 && $0.stroke == nil }
    .map { (element: $0, box: $0.outline.bounds) }
    .filter { $0.box.x < light.maxX && $0.box.maxX > light.x && $0.box.y < light.maxY }
  var showing = 0
  for x in stride(from: light.x + 0.25, to: light.maxX, by: 0.5) {
    // Only the top can show: land covers everything from the skyline down.
    for y in stride(from: light.y + 0.05, to: min(light.maxY, light.y + 4), by: 0.1) {
      if !inFront.contains(where: { $0.box.y <= y && covers($0.element, Point(x, y)) }) {
        showing += 1
      }
    }
  }
  return showing
}
