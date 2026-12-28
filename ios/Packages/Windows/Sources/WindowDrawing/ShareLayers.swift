#if canImport(SwiftUI)
  import Promises
  import SwiftUI
  import WindowEngine

  import struct WindowEngine.Picture

  /// What's shared of a window, in three parts, drawn by the same canvas as the window itself. A
  /// film draws the two that stand still once, and only what moves for each frame. It has no paper
  /// grain: at this size the engine asks for none.
  public struct ShareLayers {
    private let picture: Picture

    public init(_ facts: WindowFacts) {
      picture = WindowEngine().draw(
        facts, Placement(width: ShareCut.width, height: ShareCut.height))
    }

    @MainActor public func back() -> some View { canvas(picture.below) }

    @MainActor public func moving(at moment: Date) -> some View {
      let seconds = moment.timeIntervalSince1970
      return canvas(Batches.joined(picture.living?.elements(at: seconds) ?? []))
    }

    @MainActor public func front() -> some View { canvas(picture.above) }

    @MainActor private func canvas(_ elements: [Element]) -> some View {
      Shapes(elements: elements, mask: picture.mask).equatable()
        .frame(width: ShareCut.width, height: ShareCut.height)
    }
  }

  /// The page's look at what will be shared: the picture, or the film going round.
  public struct SharedView: View {
    private let layers: ShareLayers
    private let moves: Bool

    public init(_ facts: WindowFacts) {
      layers = ShareLayers(facts)
      moves = facts.moves
    }

    public var body: some View {
      ZStack {
        layers.back()
        if moves {
          TimelineView(.animation(minimumInterval: 1 / Double(ShareCut.framesPerSecond))) {
            moving(Int($0.date.timeIntervalSinceReferenceDate * Double(ShareCut.framesPerSecond)))
          }
        } else {
          moving(0)
        }
        layers.front()
      }
      .compositingGroup()
      .accessibilityHidden(true)
    }

    private func moving(_ count: Int) -> some View {
      layers.moving(at: ShareCut.date(ofFrame: count % ShareCut.frames))
    }
  }
#endif
