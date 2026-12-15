import SwiftUI

#if canImport(UIKit)
  import UIKit
#endif

/// The only four haptics (design §2.5).
public enum Haptic: Sendable {
  /// The door's wait starts or ends.
  case light
  /// Confirming something that cannot be undone.
  case warning
  /// A picker value changes.
  case selection
  /// A purchase or a restore the App Store confirmed (D157), Dusk's one significant completion.
  case success

  public var feedback: SensoryFeedback {
    switch self {
    case .light: .impact(weight: .light)
    case .warning: .warning
    case .selection: .selection
    case .success: .success
    }
  }

  /// For moments a view's state does not capture, such as a confirmation dialog's action.
  @MainActor
  public func play() {
    #if canImport(UIKit)
      switch self {
      case .light: UIImpactFeedbackGenerator(style: .light).impactOccurred()
      case .warning: UINotificationFeedbackGenerator().notificationOccurred(.warning)
      case .selection: UISelectionFeedbackGenerator().selectionChanged()
      case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
      }
    #endif
  }
}

/// Imperative spellings for view models (`Haptics.light()`), so the four stay the only four.
public enum Haptics {
  @MainActor public static func light() { Haptic.light.play() }
  @MainActor public static func warning() { Haptic.warning.play() }
  @MainActor public static func selection() { Haptic.selection.play() }
  @MainActor public static func success() { Haptic.success.play() }
}

extension View {
  public func tollHaptic(_ haptic: Haptic, trigger: some Equatable) -> some View {
    sensoryFeedback(haptic.feedback, trigger: trigger)
  }
}
