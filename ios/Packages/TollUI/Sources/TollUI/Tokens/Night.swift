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
      .background {
        NightScene(night: night, style: interfaceStyle(night: night, scheme: scheme))
          .allowsHitTesting(false).accessibilityHidden(true)
      }
  }
}

private func interfaceStyle(night: Bool, scheme: ColorScheme?) -> UIUserInterfaceStyle {
  if night { return .dark }
  switch scheme {
  case .dark: return .dark
  case .light: return .light
  default: return .unspecified
  }
}

/// Sets both on the window itself, as UIKit reads them: the trait on its scene, since each sheet,
/// popover and alert is its own controller and takes its traits from there; and the style on the
/// window, so the lock's end hands Match iPhone back to the phone's appearance (`.unspecified`)
/// without a relaunch, which a colour-scheme preference going back to nil doesn't always do.
private struct NightScene: UIViewRepresentable {
  let night: Bool
  let style: UIUserInterfaceStyle

  func makeUIView(context: Context) -> NightSceneView { NightSceneView() }

  func updateUIView(_ view: NightSceneView, context: Context) {
    view.set(night: night, style: style)
  }
}

final class NightSceneView: UIView {
  private var night = false
  private var style = UIUserInterfaceStyle.unspecified

  func set(night: Bool, style: UIUserInterfaceStyle) {
    guard night != self.night || style != self.style else { return }
    self.night = night
    self.style = style
    apply()
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    apply()
  }

  private func apply() {
    guard let window else { return }
    window.windowScene?.traitOverrides[NightTrait.self] = night
    window.overrideUserInterfaceStyle = style
  }
}
