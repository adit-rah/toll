import OSLog
import SwiftUI
import UIKit

/// `-TollDemo new-walk`: one launch that shows one scene after another, for renders. The renderer
/// writes `<number> <scene>` to the file `walk-next` in the app's temporary folder; once that scene has
/// stopped moving, the log says `drawn <number> <scene>` (docs/renders.md).
public struct RenderWalk<Scene: View>: View {
  private let scene: (String) -> Scene
  @State private var order: Order?

  public init(@ViewBuilder scene: @escaping (String) -> Scene) { self.scene = scene }

  private struct Order: Equatable {
    let number: String
    let name: String
  }

  public var body: some View {
    ZStack {
      if let order {
        scene(order.name).id(order.number)
      }
    }
    .task { await follow() }
  }

  private func follow() async {
    let file = FileManager.default.temporaryDirectory.appending(path: "walk-next")
    let log = Logger(subsystem: "com.advan.toll", category: "render")
    log.notice("walking")
    while !Task.isCancelled {
      let words = (try? String(contentsOf: file, encoding: .utf8))?.split(
        whereSeparator: \.isWhitespace)
      if let words, words.count == 2, String(words[0]) != order?.number {
        let next = Order(number: String(words[0]), name: String(words[1].dropFirst("new-".count)))
        order = next
        await Self.still()
        log.notice("drawn \(next.number, privacy: .public) \(String(words[1]), privacy: .public)")
        // Said again in a file: the renderer can read that the moment it's written.
        try? next.number.write(
          to: file.deletingLastPathComponent().appending(path: "walk-drawn"), atomically: true,
          encoding: .utf8)
      }
      try? await Task.sleep(for: .milliseconds(100))
    }
  }

  /// Returns once two pictures of the window, a moment apart, are the same: it has laid out and its
  /// movement has ended. A page that never stops is taken as it is after 5 seconds.
  private static func still() async {
    var before: Data?
    for _ in 0..<20 {
      try? await Task.sleep(for: .milliseconds(250))
      let now = picture()
      if now != nil, now == before { return }
      before = now
    }
  }

  private static func picture() -> Data? {
    let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
    guard let window = windows.first(where: \.isKeyWindow) ?? windows.first else { return nil }
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    return UIGraphicsImageRenderer(bounds: window.bounds, format: format).pngData { _ in
      window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
    }
  }
}
