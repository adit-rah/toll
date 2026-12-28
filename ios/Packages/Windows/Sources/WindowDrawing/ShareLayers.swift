#if canImport(SwiftUI)
  import Promises
  import SwiftUI
  import WindowEngine

  import struct WindowEngine.Picture

  /// The page's look at what will be shared: the picture, or the film going round.
  public struct SharedView: View {
    private let picture: Picture
    private let moves: Bool

    public init(_ facts: WindowFacts) {
      picture = ShareLayers(facts).picture
      moves = facts.moves
    }

    public var body: some View {
      Group {
        if moves {
          TimelineView(.animation(minimumInterval: 1 / Double(ShareCut.framesPerSecond))) {
            frame(Int($0.date.timeIntervalSinceReferenceDate * Double(ShareCut.framesPerSecond)))
          }
        } else {
          frame(0)
        }
      }
      .frame(width: ShareCut.width, height: ShareCut.height)
      .accessibilityHidden(true)
    }

    private func frame(_ count: Int) -> some View {
      PictureView(
        picture: picture, now: ShareCut.date(ofFrame: count % ShareCut.frames), runs: false)
    }
  }

  /// What's shared of a window, in three parts, drawn by the window's own views. A film draws the
  /// two that stand still once, and only what moves for each frame.
  public struct ShareLayers {
    fileprivate let picture: Picture

    public init(_ facts: WindowFacts) {
      picture = WindowEngine().draw(
        facts, Placement(width: ShareCut.width, height: ShareCut.height))
    }

    @MainActor public func back(at now: Date) -> some View {
      part(now) {
        $0.living = nil
        $0.above = []
      }
    }

    @MainActor public func moving(at now: Date) -> some View {
      part(now) {
        $0.below = []
        $0.above = []
      }
    }

    @MainActor public func front(at now: Date) -> some View {
      part(now) {
        $0.below = []
        $0.living = nil
      }
    }

    @MainActor private func part(_ now: Date, _ only: (inout Picture) -> Void) -> some View {
      var some = picture
      only(&some)
      return PictureView(picture: some, now: now, runs: false)
        .frame(width: ShareCut.width, height: ShareCut.height)
    }
  }
#endif
