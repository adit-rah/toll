import Foundation
import Promises
import StandIns
import Testing

@testable import WindowEngine

private let place = Placement(width: 390, height: 844, horizon: 270, words: Nights.eveningWords)
private let moving = Nights.windows.filter { $0 != .plainSky }

private func window(_ id: String) -> WindowID { WindowID(rawValue: id) }

private func picture(_ id: WindowID, _ now: Date, moves: Bool = true) -> Picture {
  WindowEngine().draw(Nights.facts(id, now, moves: moves), place)
}

/// The moving shapes well inside the picture, where nothing has any business appearing.
private func inside(_ living: Living, _ date: Date) -> [Box] {
  living.elements(at: date.timeIntervalSince1970).map(\.outline.bounds).filter {
    $0.midX > 25 && $0.midX < 365 && $0.midY > 25 && $0.midY < 819
  }
}

/// From one frame to the next, everything in view was already there, close by.
@Test(arguments: moving)
func nothingThatMovesJumps(id: WindowID) throws {
  let lock = Nights.usual.lock
  let living = try #require(picture(id, lock.addingTimeInterval(-1200)).living)
  // Rain falls 17 points a frame; nothing else comes near it.
  let reach = id == window("rain") ? 20.0 : 6
  for start in [1200.0, 601, 222, 148, 75, 3] {
    let first = lock.addingTimeInterval(-start - 1 / 15)
    var earlier = living.elements(at: first.timeIntervalSince1970).map(\.outline.bounds)
    for frame in 0..<30 {
      let date = lock.addingTimeInterval(-start + Double(frame) / 15)
      let now = inside(living, date)
      let lost = now.filter { box in
        !earlier.contains { hypot($0.midX - box.midX, $0.midY - box.midY) < reach }
      }
      #expect(lost.count <= now.count / 50, "\(lost.prefix(3)) at \(start) - \(frame)")
      earlier = living.elements(at: date.timeIntervalSince1970).map(\.outline.bounds)
    }
  }
}

@Test(arguments: moving)
func withReduceMotionEveryThingStandsStillAndIsStillThere(id: WindowID) throws {
  let still = try #require(picture(id, Nights.toronto(23, 20), moves: false).living)
  #expect(!still.moves)
  #expect(!still.elements(at: 0).isEmpty)
  #expect(still.elements(at: 0) == still.elements(at: 12345.6))
}

@Test(arguments: moving)
func theMovingAreaHoldsWhatMoves(id: WindowID) throws {
  let living = try #require(picture(id, Nights.toronto(23, 20)).living)
  let area = living.area
  for second in stride(from: 0.0, to: 400, by: 0.9) {
    for element in living.elements(at: Nights.usual.lock.timeIntervalSince1970 - second) {
      let box = element.outline.bounds
      // Off the picture needs no drawing.
      if box.maxX < 0 || box.x > 390 || box.maxY < 0 || box.y > 844 { continue }
      #expect(max(box.y, 0) >= area.y - 0.5 && min(box.maxY, 844) <= area.maxY + 0.5)
      #expect(max(box.x, 0) >= area.x - 0.5 && min(box.maxX, 390) <= area.maxX + 0.5)
    }
  }
}

/// The widest moving shape is the boat's hull.
private func hull(_ elements: [Element]) -> Box? {
  elements.filter { $0.role == .living && $0.stroke == nil && $0.opacity >= 1 }
    .map(\.outline.bounds).max { $0.width < $1.width }
}

@Test func theRowerIsHomeAndTiedUpWhenItLocks() throws {
  let lock = Nights.usual.lock
  let evening = try #require(picture(window("lake"), lock.addingTimeInterval(-900)).living)
  let locked = try #require(picture(window("lake"), lock).living)
  let arriving = try #require(hull(evening.elements(at: lock.timeIntervalSince1970 - 0.05)))
  let tied = try #require(hull(locked.elements(at: 0)))
  // By the jetty under the cabin, far off and so small, and where the last stroke left it.
  #expect(abs(tied.midX - 0.795 * 390) < 4 && abs(tied.maxY - 280) < 5 && tied.width < 12)
  #expect(abs(arriving.midX - tied.midX) < 1 && abs(arriving.maxY - tied.maxY) < 1)
  // Out on the water it's near and large, and rows left to right, a stroke at a time.
  let far = try #require(hull(evening.elements(at: lock.timeIntervalSince1970 - 900)))
  #expect(far.width > 40 && abs(far.maxY - 317) < 8)
  // Nobody is left in it.
  #expect(locked.elements(at: 0).count < evening.elements(at: 0).count)
}

@Test func theLandGoesByWithoutAGap() throws {
  let train = try #require(picture(window("train"), Nights.toronto(23, 20)).living)
  for second in stride(from: 0.0, to: 1000, by: 7.3) {
    let hills = train.elements(at: Nights.usual.lock.timeIntervalSince1970 - second)
      .filter { $0.stroke == nil && $0.outline.bounds.width > 300 }
    for x in stride(from: 1.0, to: 390, by: 13) {
      #expect(hills.contains { covers($0, Point(x, 300)) }, "sky under the land at \(x), \(second)")
    }
  }
}

@Test(arguments: ["rain", "train"])
func theSmallLightsOnlyGoOut(id: String) {
  var before = Double.infinity
  for minutes in stride(from: 150.0, through: 0, by: -0.5) {
    let now = Nights.usual.lock.addingTimeInterval(-minutes * 60)
    let lit = picture(window(id), now).elements(at: 0).filter { $0.role == .lamp }
      .map(\.opacity).reduce(0, +)
    #expect(lit <= before + 0.001, "a light came on \(minutes) minutes before")
    before = lit
  }
}

@Test func theStreetStaysUnderWideWords() {
  let words = [Box(x: 24, y: 68, width: 160, height: 120)]
  let rain = WindowEngine().draw(
    Nights.facts(window("rain"), Nights.toronto(23, 20)),
    Placement(width: 375, height: 667, horizon: 300, words: words))
  let land = rain.elements(at: 0).filter { $0.role == .land || $0.role == .lamp }
  for x in stride(from: 24.0, to: 130, by: 3) {
    #expect(!land.contains { covers($0, Point(x, 184)) }, "a house behind the words at \(x)")
  }
}

@Test func aPointCanBeSetFromTheTopOrTheBottom() {
  let text = PathText(width: 100, horizon: 50, bottom: 200, scale: 2)
  #expect(text.points("0 1 t4 .5 0 b-10 1 0 b") == [Point(2, 8), Point(50, 180), Point(100, 204)])
  #expect(text.read("M 0 0 tx") == nil)
}

/// How many points of the light's face have a house in front.
private func covered(_ picture: Picture) -> Int {
  let all = picture.elements(at: 0)
  guard let at = all.firstIndex(where: { $0.role == .light }) else { return 0 }
  let light = all[at].outline.bounds
  let houses = all[(at + 1)...].filter { $0.role == .land && $0.opacity >= 1 && $0.stroke == nil }
  var count = 0
  for x in stride(from: light.x + 0.5, to: light.maxX, by: 1) {
    for y in stride(from: light.y + 0.5, to: light.maxY, by: 2)
    where houses.contains(where: { covers($0, Point(x, y)) }) {
      count += 1
    }
  }
  return count
}

/// Over the street nothing stands in front of it, until it goes down behind the far end.
@Test(arguments: [
  Placement(width: 390, height: 844, horizon: 270, words: Nights.eveningWords),
  Placement(width: 375, height: 667, horizon: 250, words: Nights.eveningWords),
  Placement(width: 320, height: 568), Placement(width: 430, height: 932),
  Placement(width: 338, height: 354, style: .widget),
  Placement(width: 338, height: 158, style: .widget),
  Placement(width: 158, height: 158, style: .widget),
  Placement(width: 170, height: 252, style: .widget, horizon: 166),
])
func theLightHangsClearOverTheStreet(place: Placement) {
  for minutes in stride(from: 300.0, through: 60, by: -10) {
    let facts = Nights.facts(window("rain"), Nights.usual.lock.addingTimeInterval(-minutes * 60))
    let picture = WindowEngine().draw(facts, place)
    let light = picture.below.first { $0.role == .light }?.outline.bounds
    let horizon = picture.below.first { $0.role == .sky }?.outline.bounds.maxY ?? 0
    // The far end of the street stands this much above the horizon, smaller in a small picture.
    let scale = place.height >= 400 ? 1 : place.height >= 200 ? 0.72 : 0.42
    if let light, light.maxY < horizon - 72 * scale {
      #expect(covered(picture) == 0, "\(minutes) minutes before")
    }
  }
}
