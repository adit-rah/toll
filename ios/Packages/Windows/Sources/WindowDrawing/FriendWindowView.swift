#if canImport(SwiftUI)
  import Promises
  import SwiftUI
  import WindowEngine

  import struct WindowEngine.Picture

  /// A friend's window: small in its frame, or behind a whole page.
  public struct FriendWindowView: View {
    private let window: FriendWindow
    private let now: Date
    private let sky: SkyPlace
    private let behind: Placement?
    private let bare: Bool

    /// `behind` is where a page has its words and its land, in this view's points. Without it it's the
    /// small one, and `bare` is the view out of that alone, with no shape or frame.
    public init(
      _ window: FriendWindow, now: Date, sky: SkyPlace, behind: Placement? = nil,
      bare: Bool = false
    ) {
      self.bare = bare
      self.window = window
      self.now = now
      self.sky = sky
      self.behind = behind
    }

    public var body: some View {
      GeometryReader { space in
        PictureView(picture: picture(space.size), now: now, runs: false)
      }
      .accessibilityHidden(true)
    }

    private func picture(_ size: CGSize) -> Picture {
      guard let behind else {
        return WindowEngine().friend(
          window, now: now, sky: sky, width: size.width, height: size.height, bare: bare)
      }
      return WindowEngine().friend(
        window, now: now, sky: sky, behind: behind.sized(size))
    }
  }
#endif
