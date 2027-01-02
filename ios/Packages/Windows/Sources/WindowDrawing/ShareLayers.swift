#if canImport(SwiftUI)
  import Promises
  import SwiftUI
  import WindowEngine

  import struct WindowEngine.Picture

  /// What's shared of a window, in three parts, drawn by the same canvas as the window itself. A
  /// film draws the two that stand still once, and only what moves for each frame. It has no paper
  /// grain: at this size the engine asks for none.
  public struct ShareLayers: Sendable {
    private let picture: Picture
    private let now: Date

    public init(_ facts: WindowFacts) {
      picture = WindowEngine().draw(facts, ShareCut.placement)
      now = facts.now
    }

    /// A film is over before a cloud gets anywhere, so they stand where they are now.
    @MainActor public func back() -> some View {
      canvas(picture.cloudy(at: now.timeIntervalSince1970))
    }

    /// The one part of the picture that moves, when anything does.
    public var area: CGRect? { picture.living?.area.rect }

    /// What moves, where it is at `moment`. It's worked out off the main thread.
    public func elements(at moment: Date) async -> [Element] {
      Batches.joined(picture.living?.elements(at: moment.timeIntervalSince1970) ?? [])
    }

    /// Those shapes, on a canvas no bigger than the ground they cover, so a frame takes little.
    @MainActor public func moving(_ elements: [Element], in area: CGRect) -> some View {
      Shapes(elements: elements, mask: picture.mask, origin: area.origin)
        .frame(width: area.width, height: area.height)
    }

    @MainActor public func front() -> some View { canvas(picture.above) }

    @MainActor fileprivate func all(at moment: Date) -> some View {
      canvas(Batches.joined(picture.living?.elements(at: moment.timeIntervalSince1970) ?? []))
    }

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
      layers.all(at: ShareCut.date(ofFrame: count % ShareCut.frames))
    }
  }
#endif
