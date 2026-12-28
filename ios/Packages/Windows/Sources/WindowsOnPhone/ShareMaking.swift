#if os(iOS)
  import Promises
  import SwiftUI
  import UIKit
  import WindowDrawing
  import WindowEngine

  /// Makes the file, when asked. The drawing is SwiftUI's, which draws on the main thread only, so a
  /// film gives the thread back after each frame. Laying frames out and writing them happen off it.
  @MainActor enum ShareMaking {
    /// Nil when it wasn't made: stopped, no room, Low Power. Nothing is left behind.
    static func make(_ window: WindowID, film: Bool, mark: some View) async -> URL? {
      guard allowed(film) else { return nil }
      do {
        let url = try ShareFiles.url(film: film)
        let layers = ShareLayers(ShareCut.facts(window, film: film))
        let start = ShareCut.date(ofFrame: 0)
        let back = try image(layers.back(at: start))
        let front = try image(
          ZStack(alignment: .bottom) {
            layers.front(at: start)
            mark
          })
        if film {
          let writer = try FilmWriter(to: url)
          do {
            for frame in 0..<ShareCut.frames {
              try Task.checkCancellation()
              guard allowed(film) else { throw NotMade() }
              let moving = try image(layers.moving(at: ShareCut.date(ofFrame: frame)))
              try await writer.add([back, moving, front])
              await Task.yield()
            }
            try await writer.finish()
          } catch {
            await writer.stop()
            throw error
          }
        } else {
          let moving = try image(layers.moving(at: start))
          try await Paper.writePicture([back, moving, front], to: url)
        }
        try Task.checkCancellation()
        return url
      } catch {
        ShareFiles.clear()
        return nil
      }
    }

    private static func allowed(_ film: Bool) -> Bool {
      ShareCut.canMake(film: film, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
    }

    private static func image(_ view: some View) throws -> CGImage {
      let renderer = ImageRenderer(content: view)
      renderer.scale = ShareCut.scale
      guard let image = renderer.cgImage else { throw NotMade() }
      return image
    }
  }
#endif
