import Observation
import SwiftUI
import TollCore
import TollData
import TollUI

/// Where the tilt has moved Tonight's stars. An object, so a reading re-runs only the views that
/// move a layer (`TiltedLayer`), never the sky's drawing.
@MainActor
@Observable
final class SkyTiltModel {
  private(set) var tilt = SkyTilt()

  /// Follows the phone while `moves`; otherwise the layers ease back to their places and stay.
  func follow(_ moves: Bool) async {
    guard moves else {
      withAnimation(Motion.movement) { tilt = SkyTilt() }
      return
    }
    // Afresh each time: however the phone is held now is still.
    var next = SkyTilt()
    var last: TimeInterval?
    let rate = TollConfig.defaults.sky.tonightTiltRate
    for await sample in DeviceTilt.shared.samples(perSecond: rate) {
      next.take(sample.reading, after: last.map { sample.time - $0 } ?? 0)
      last = sample.time
      // Under a hundredth of a point isn't worth a frame.
      if abs(next.x - tilt.x) + abs(next.y - tilt.y) > 0.001 { tilt = next }
    }
  }
}

/// One layer of the sky, drawn once and moved at most `points` by the tilt.
struct TiltedLayer<Content: View>: View {
  let points: Double
  let model: SkyTiltModel
  let content: Content

  var body: some View {
    content.offset(x: model.tilt.x * points, y: model.tilt.y * points)
  }
}
