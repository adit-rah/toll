import Foundation

/// A window's land: what stands behind the moving thing, what stands in front, and the shapes the
/// light goes down behind.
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
        // In one color there's land that goes by, and no small thing.
        if builder.oneColor, layer.every == nil { continue }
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
      } else if layer.beyond == true || layer.kind == .stars {
        beyond += builder.elements(layer)
      } else {
        behind += builder.elements(layer)
      }
    }
    hiding = builder.hiding
  }
}
