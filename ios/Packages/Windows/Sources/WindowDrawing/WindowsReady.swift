#if canImport(SwiftUI)
  import Promises
  import SwiftUI

  extension EnvironmentValues {
    /// Drawn beside everything else, for what nobody waits for. Its first frame is empty, so what's seen
    /// is never drawn like this.
    @Entry var drawsAside = false
  }

  extension View {
    /// The first time after an install that a small window in its frame is drawn, iPhone takes a third of a
    /// second to get ready for it, and Friends stood still under the finger. So one of each shape is drawn
    /// behind the first page, once that has come, and taken away again.
    public func readiesWindows() -> some View { background { WindowsReady() } }
  }

  private struct WindowsReady: View {
    @State private var draws = false

    var body: some View {
      ZStack {
        if draws {
          ForEach(WindowLook.Shape.allCases, id: \.self) { shape in
            FriendWindowView(
              FriendWindow(
                look: WindowLook(window: .rooftops, shape: shape, frame: .night), hour: .evening,
                lightIsOn: true),
              now: Date(timeIntervalSince1970: 0), sky: Self.anywhere)
          }
        }
      }
      .frame(width: Self.side, height: Self.side)
      .environment(\.drawsAside, true)
      .accessibilityHidden(true)
      .allowsHitTesting(false)
      .task {
        try? await Task.sleep(for: .seconds(Self.waits))
        draws = !Task.isCancelled
        try? await Task.sleep(for: .seconds(Self.stays))
        draws = false
      }
    }

    private static let anywhere = SkyPlace(
      city: "", latitude: 0, longitude: 0, timeZone: "GMT", snowyWinters: false)
    private static let side = 60.0
    /// The first page has come and stands still by then.
    private static let waits = 0.5
    private static let stays = 2.0
  }
#endif
