#if os(iOS)
  import Promises
  import SwiftUI
  import UIKit
  import WindowDrawing
  import WindowEngine

  /// How making one ended. Stopped by the person is no fault, and nothing is said about it.
  public enum ShareMade: Sendable {
    case file(URL)
    case stopped
    case failed
  }

  /// Makes the file, when asked. The drawing is SwiftUI's, which draws on the main thread only, so it
  /// draws the two still parts once and then only what moves, a frame at a time, and gives the thread
  /// back between them. What moves is worked out, laid out and written off it.
  @MainActor enum ShareMaking {
    /// Nothing is left behind unless there's a file.
    static func make(_ window: WindowID, film: Bool, mark: some View) async -> ShareMade {
      let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
      for moves in ShareCut.tries(film: film, lowPower: lowPower) {
        do {
          let url = try await write(window, film: moves, mark: mark)
          try Task.checkCancellation()
          return .file(url)
        } catch {
          ShareFiles.clear()
          if Task.isCancelled { return .stopped }
        }
      }
      return .failed
    }

    private static func write(_ window: WindowID, film: Bool, mark: some View) async throws -> URL {
      let url = ShareFiles.url(film: film)
      let layers = ShareLayers(ShareCut.facts(window, film: film))
      let back = Paper.Layer(image: try image(layers.back()))
      try await breathe()
      let front = Paper.Layer(
        image: try image(
          ZStack(alignment: .bottom) {
            layers.front()
            mark
          }))
      try await breathe()
      guard film else {
        try await Paper.writePicture(
          [back] + (try await moving(layers, frame: 0)) + [front], to: url)
        return url
      }
      let writer = try FilmWriter(to: url)
      do {
        for frame in 0..<ShareCut.frames {
          // Low Power coming on halfway ends the film, and the picture is made instead.
          guard !ProcessInfo.processInfo.isLowPowerModeEnabled else { throw NotMade() }
          try await writer.add([back] + (try await moving(layers, frame: frame)) + [front])
          try await breathe()
        }
        try await writer.finish()
      } catch {
        await writer.stop()
        throw error
      }
      return url
    }

    private static func moving(_ layers: ShareLayers, frame: Int) async throws -> [Paper.Layer] {
      guard let area = layers.area else { return [] }
      let elements = await layers.elements(at: ShareCut.date(ofFrame: frame))
      return [Paper.Layer(image: try image(layers.moving(elements, in: area)), place: area)]
    }

    /// Long enough for a touch to be heard. It throws once they've stopped it.
    private static func breathe() async throws {
      try await Task.sleep(for: .milliseconds(2))
    }

    private static func image(_ view: some View) throws -> CGImage {
      let renderer = ImageRenderer(content: view)
      renderer.scale = ShareCut.scale
      guard let image = renderer.cgImage else { throw NotMade() }
      return image
    }
  }
#endif
