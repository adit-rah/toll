import Foundation

/// One house on a street, in meters: from and to how far off, and how high.
private struct House {
  var near: Double
  var far: Double
  var high: Double
  var gable: Bool

  init(_ row: [Double]) {
    (near, far, high, gable) = (row[0], row[1], row[2], row[3] == 1)
  }
}

/// A wet street with houses on both sides, seen from above the pavement. The land under it is a
/// layer of its own.
struct Street {
  private static let eye = 4.2
  private static let half = 5.2
  private static let focal = 400.0

  let builder: Builder
  let layer: WindowSpec.Layer
  private let haze: Tint
  private let dark: Tint

  init(_ builder: Builder, _ layer: WindowSpec.Layer) {
    (self.builder, self.layer) = (builder, layer)
    haze = builder.palette.far.mixed(builder.palette.sky[3], 0.30)
    dark = builder.palette.near
  }

  private var k: Double { builder.k }
  private var end: Point { Point(builder.stage.width / 2, builder.horizon - 6 * k) }

  private func at(_ x: Double, _ y: Double, _ z: Double) -> Point {
    let size = Street.focal * k / z
    return Point(end.x + size * x, end.y - size * (y - Street.eye))
  }

  /// Farther off, more of a color is the air's.
  private func far(_ tint: Tint, _ z: Double) -> Tint {
    tint.mixed(haze, pow(((z - 8) / 62).clamped(), 0.8))
  }

  private func shape(_ steps: [Step], _ tint: Tint, _ opacity: Double = 1) -> Element {
    var element = Element(.land, .path(steps), .solid(tint), opacity: opacity)
    element.open = true
    return element
  }

  private func steps(_ points: [Point]) -> [Step] {
    [.move(points[0])] + points.dropFirst().map { .line($0) } + [.close]
  }

  func elements() -> [Element] {
    var out: [Element] = []
    var dice = Dice(layer.seed ?? 0)
    for (side, rows) in [(-1.0, layer.left ?? []), (1.0, layer.right ?? [])] {
      out.append(
        shape(
          steps([
            at(side * Street.half, 0.02, 5), at(side * 3.5, 0.02, 5), at(side * 3.5, 0.02, 58),
            at(side * Street.half, 0.02, 58),
          ]), builder.palette.mid.mixed(builder.palette.far, 0.35), 0.55))
      // In a wide small picture the far end of the right side would stand before the light.
      let shown = side > 0 && builder.stage.height < 250 ? Array(rows.prefix(2)) : rows
      let houses = shown.map { fitted(House($0)) }
      for i in houses.indices.reversed() {
        out += draw(houses[i], side, behind: i > 0 ? houses[i - 1].high : 99, &dice)
      }
    }
    return out
  }

  /// Roofs stay under what stands in the sky.
  private func fitted(_ house: House) -> House {
    guard let reach = builder.stage.reach else { return house }
    let room = (end.y - reach - 34 * k) * house.near / (Street.focal * k)
    var house = house
    house.high = min(
      house.high, max(Street.half, Street.eye + room - (house.gable ? 2.8 : 0.4)))
    return house
  }

  /// `behind` is how high its nearer neighbor is, which hides that much of its end wall.
  private func draw(_ house: House, _ side: Double, behind: Double, _ dice: inout Dice) -> [Element]
  {
    let (z0, z1, h, deep) = (house.near, house.far, house.high, 9.0)
    let colors = builder.palette
    let x = { (v: Double) in side * (Street.half + v) }
    let face = far(colors.mid.mixed(dark, 0.45), z0 * 0.55 + z1 * 0.45)
    let wall = far(colors.mid.mixed(dark, 0.05), z0)
    var out: [Element] = []

    if h + (house.gable ? 2.6 : 0) > behind {
      let peak = house.gable ? [at(x(deep / 2), h + 2.6, z0)] : []
      out.append(
        shape(
          steps(
            [at(x(0), 0, z0), at(x(0), h, z0)] + peak + [at(x(deep), h, z0), at(x(deep), 0, z0)]),
          wall))
      if house.gable {
        let (a, b) = (x(deep / 2 - 0.55), x(deep / 2 + 0.55))
        out.append(
          shape(
            steps([at(a, h + 1.6, z0), at(a, h + 4.1, z0), at(b, h + 4.1, z0), at(b, h + 1.6, z0)]),
            wall))
      } else {
        out.append(
          shape(
            steps([
              at(x(0), h, z0), at(x(0), h + 0.35, z0), at(x(deep), h + 0.35, z0),
              at(x(deep), h, z0),
            ]),
            wall.mixed(colors.sky[3], 0.16)))
      }
    }

    /// Part of the front, from the ground up and along the street.
    func front(_ low: Double, _ high: Double, _ from: Double, _ to: Double) -> [Step] {
      steps([at(x(0), low, from), at(x(0), high, from), at(x(0), high, to), at(x(0), low, to)])
    }
    out.append(shape(front(0, h, z0, z1), face))
    out.append(shape(front(h, h + 0.35, z0, z1), face.mixed(colors.sky[3], 0.20)))

    let bays = max(1, Int((z1 - z0 - 0.6) / 2.7))
    let step = (z1 - z0) / Double(bays)
    let share = litShare
    var (panes, doors): ([Step], [Step]) = ([], [])
    var lights: [Element] = []
    for bay in 0..<bays {
      let z = z0 + step * (Double(bay) + 0.5)
      var y = 3.1 + 0.75
      while y + 1.65 < h {
        let pane = front(y, y + 1.65, z - 0.62, z + 0.62)
        let order = dice.roll()
        panes += pane
        // Each one fades out in its own turn as the evening goes.
        let on = z > 8.5 ? ((share - order) / 0.01).clamped() : 0
        if on > 0 {
          lights.append(lamp(pane, Palette.lamp.mixed(face, min(0.5, z / 110)), 0.95 * on))
        }
        y += 3.1
      }
      let door = front(bay % 3 == 1 ? 0.15 : 0.9, 2.35, z - 0.55, z + 0.55)
      doors += door
      let on = bay % 3 == 2 ? builder.moment[.eve] : 0
      let late = bay % 5 == 2 ? builder.moment[.late] * (1 - builder.moment.last) : 0
      if builder.stage.isPage, on + late > 0.01 {
        lights.append(lamp(door, Palette.lamp.mixed(face, 0.12), 0.8 * (on + late)))
      }
    }
    if !panes.isEmpty { out.append(shape(panes, face.mixed(dark, 0.42), 0.8)) }
    out.append(shape(doors, face.mixed(dark, 0.55), 0.8))
    return out + lights
  }

  private var litShare: Double {
    let moment = builder.moment
    if moment.locked { return 0 }
    if moment.last > 0 { return Tuning.streetLate * pow(1 - moment.last, 1.4) }
    let evening =
      builder.stage.isPage ? Tuning.streetInEvening : Tuning.streetInEveningSmall
    return moment[.eve] * evening + moment[.late] * Tuning.streetLate
  }

  private func lamp(_ steps: [Step], _ tint: Tint, _ opacity: Double) -> Element {
    Element(.lamp, .path(steps), .solid(tint), opacity: opacity)
  }
}
