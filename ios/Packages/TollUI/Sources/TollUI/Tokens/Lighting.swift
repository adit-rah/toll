import Observation
import SwiftUI

/// Reference-type tilt light vector so 30 Hz gyroscopic updates only re-evaluate the leaf sky and
/// rim-highlight views that read `x` or `y`, never the whole view tree.
@MainActor
@Observable
public final class TiltLightSource {
  public var x: Double = 0
  public var y: Double = 0

  public static let still = TiltLightSource()

  public init(x: Double = 0, y: Double = 0) {
    self.x = x
    self.y = y
  }

  public func update(x: Double, y: Double) {
    self.x = x
    self.y = y
  }
}

extension EnvironmentValues {
  /// Live subtle tilt vector injected once at the app root; stays at zero in Night mode, Low Power
  /// Mode, Reduce Motion, and demo launches.
  @Entry public var tiltSource: TiltLightSource = .still
}

extension View {
  /// Tactile sunlit archival paper ground for Light mode (D167): an ultra-subtle overhead sheen and
  /// fine cellulose grain with zero muddy wash. Plain `TollColor.bg` in Dark, Night, or Increase
  /// Contrast.
  public func tollPaperCanvas() -> some View {
    background { PaperCanvasGround() }
  }
}

private struct PaperCanvasGround: View {
  @Environment(\.colorScheme) private var scheme
  @Environment(\.night) private var isNight
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    if !isNight && scheme == .light && contrast != .increased {
      ZStack {
        TollColor.bg
          .colorEffect(DuskShader.paperGrain(strength: 0.011))
        LinearGradient(
          stops: [
            .init(color: Color(red: 0.99, green: 0.97, blue: 0.93).opacity(0.32), location: 0),
            .init(color: .clear, location: 0.55),
          ],
          startPoint: .top, endPoint: .bottom)
      }
      .ignoresSafeArea()
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    } else {
      TollColor.bg
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
  }
}
