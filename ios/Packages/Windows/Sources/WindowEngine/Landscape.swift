import Foundation

/// A window's land at one size: what stands behind the moving thing, what stands in front, and the
/// shapes the light goes down behind.
struct Landscape {
  /// What the light hangs in front of.
  var beyond: [Element] = []
  var behind: [Element] = []
  var living: Living?
  var front: [Element] = []
  var hiding: [Outline] = []

  init(_ spec: WindowSpec, _ builder: Builder, occasion: WindowEngine.Occasion, moving: Bool) {
    var builder = builder
    var passedLiving = false
    for layer in spec.layers {
      if layer.isAlive {
        passedLiving = true
        if builder.oneColor { continue }
        builder.hiding += builder.movingHides(layer, moving: moving && occasion.moves)
        let alive = builder.alive(
          layer, anchor: occasion.span?.lock.timeIntervalSince1970 ?? 0,
          moves: occasion.moves && moving)
        if moving {
          living = Living.both(living, alive)
        } else {
          // A widget is one still picture: the thing is drawn where it rests, among the land.
          behind += alive?.elements(at: 0) ?? []
        }
      } else if passedLiving, moving {
        front += builder.elements(layer)
      } else if layer.beyond == true {
        beyond += builder.elements(layer)
      } else {
        behind += builder.elements(layer)
      }
    }
    hiding = builder.hiding
  }

  /// How far down the light's top has to go to be gone, under a light this wide.
  func skyline(_ stage: Stage) -> Double {
    Skyline.lowest(
      hiding, from: stage.lightX - stage.lightWidth / 2, to: stage.lightX + stage.lightWidth / 2)
      ?? stage.horizon
  }
}
