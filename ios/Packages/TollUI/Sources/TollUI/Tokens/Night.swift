import SwiftUI
import UIKit

/// The Night palette's one switch (D166): a trait every `TollColor` token reads, set once at the
/// app's root from TollCore's `Palette`, so no screen checks the hour. Sheets, popovers and pushed
/// screens inherit it from there. It is bridged both ways, so SwiftUI's environment and UIKit's
/// trait collection always agree.
public struct NightTrait: UITraitDefinition {
  public static let defaultValue = false
  public static let affectsColorAppearance = true
  public static let name = "Night"
  public static let identifier = "com.advan.toll.night"
}

private struct NightKey: EnvironmentKey {
  static let defaultValue = false
}

extension NightKey: UITraitBridgedEnvironmentKey {
  static func read(from traitCollection: UITraitCollection) -> Bool {
    traitCollection[NightTrait.self]
  }

  static func write(to mutableTraits: inout any UIMutableTraits, value: Bool) {
    mutableTraits[NightTrait.self] = value
  }
}

extension EnvironmentValues {
  /// Inside the night's hours (`Palette.night`): the tokens take their Night values.
  public var night: Bool {
    get { self[NightKey.self] }
    set { self[NightKey.self] = newValue }
  }
}

extension View {
  /// Draws everything under it in the Night palette while `night` holds, whatever the appearance:
  /// dark system chrome (status bar, sheets, alerts, keyboards) under Night's tokens. Otherwise
  /// the person's own appearance, or the system's when `scheme` is nil. The switch has no
  /// transition (design §2.5).
  public func tollPalette(night: Bool, scheme: ColorScheme?) -> some View {
    environment(\.night, night)
      .preferredColorScheme(night ? .dark : scheme)
      .background {
        NightScene(night: night).allowsHitTesting(false).accessibilityHidden(true)
      }
  }
}

/// Sets the trait on the window's scene as well: each sheet, popover and alert is its own UIKit
/// controller, which takes its traits from the scene rather than from the view that presents it.
private struct NightScene: UIViewRepresentable {
  let night: Bool

  func makeUIView(context: Context) -> NightSceneView { NightSceneView() }

  func updateUIView(_ view: NightSceneView, context: Context) { view.night = night }
}

final class NightSceneView: UIView {
  var night = false {
    didSet { if night != oldValue { apply() } }
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    apply()
  }

  private func apply() {
    window?.windowScene?.traitOverrides[NightTrait.self] = night
  }
}
