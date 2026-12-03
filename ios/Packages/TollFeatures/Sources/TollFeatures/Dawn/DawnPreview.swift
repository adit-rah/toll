import SwiftUI
import TollCore
import TollData
import TollUI

/// Settings › Dawn's See it (D123, design §2.5): the same light compressed into `previewSeconds`,
/// dark, the rise, full light, brightness and all, then back with the system push. A tap goes
/// back sooner. The person's brightness is put back either way.
struct DawnPreview: View {
  let config: TollConfig.Dawn
  /// Demos hold one moment of it and leave the screen alone.
  var pinned: TimeInterval?
  @State private var elapsed: TimeInterval = 0
  @Environment(\.dismiss) private var dismiss

  /// About thirty frames a second: the preview moves in seconds what the night moves in minutes.
  private static let frame: Duration = .milliseconds(33)

  var body: some View {
    DawnGlow(light: DawnLight.preview(pinned ?? elapsed, config: config))
      .contentShape(Rectangle())
      .onTapGesture { dismiss() }
      .accessibilityElement()
      .accessibilityLabel(Copy.Dawn.seeIt)
      .accessibilityHint(Copy.Dawn.seeItDetail(seconds: config.previewSeconds))
      .accessibilityAddTraits(.isButton)
      .accessibilityAction { dismiss() }
      .toolbar(.hidden, for: .navigationBar)
      .toolbar(.hidden, for: .tabBar)
      .statusBarHidden(true)
      .persistentSystemOverlays(.hidden)
      .task {
        guard pinned == nil else { return }
        let start = Date()
        while !Task.isCancelled {
          elapsed = Date().timeIntervalSince(start)
          let light = DawnLight.preview(elapsed, config: config)
          if light.phase == .over { break }
          DawnDevice.shared.light(light.brightness)
          try? await Task.sleep(for: Self.frame)
        }
        guard !Task.isCancelled else { return }
        dismiss()
      }
      .onDisappear { if pinned == nil { DawnDevice.shared.restore() } }
  }
}

extension HomeDestination {
  /// The moment a demo render holds See it at (docs/renders.md); nil in the app.
  static var pinnedPreview: TimeInterval? {
    #if DEBUG
      return DemoScenario.current?.dawnPreviewAt
    #else
      return nil
    #endif
  }
}
