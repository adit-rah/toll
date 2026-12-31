import Foundation
import Promises

extension WindowEngine {
  /// A friend's window: the same view, small, at their hour, in its frame. It's given their hour
  /// and whether their light is on, and nothing that could show they're awake.
  public func friend(
    _ window: FriendWindow, now: Date, sky: SkyPlace, width: Double, height: Double,
    bare: Bool = false
  ) -> Picture {
    let look = window.look
    let spec = WindowSpec.named(look.window)
    let height = look.shape == .round && !bare ? width : height
    let placement = Placement(
      width: width, height: height, style: .widget,
      light: .hanging(bare || window.hour == .day ? 0 : Tuning.friendsLight))
    var stage = Stage(placement, spec: spec)
    stage.horizon = (height * 0.68).rounded()
    stage.scale = width / 390 * 1.25
    stage.evening = width * (spec.evening[0] < 0.6 ? 0.6 : 0.68)
    stage.lightWidth = max(8, width * 0.085)
    stage.ceiling = 18
    // With no frame it's a whole widget, with a name over the top of it: the light hangs lower.
    if bare {
      stage.horizon = (height * 0.78).rounded()
      stage.evening = width * 0.78
      stage.scale = width / 390
      stage.ceiling = height * 0.38
    }

    var picture = compose(
      spec, Self.moment(window), stage, placement,
      Occasion(now: now, span: nil, place: sky, moves: false, light: window.lightIsOn))
    if bare { return picture }

    let outline = WindowEngine.outline(look.shape, width: width, height: height)
    let frame = WindowEngine.frameTint(look.frame)
    let bar = max(3, (width * 0.034).rounded())
    if look.shape == .panes {
      for box in [
        Box(x: 0, y: height * 0.42, width: width, height: bar * 0.7),
        Box(x: width / 2 - bar * 0.35, y: 0, width: bar * 0.7, height: height),
      ] {
        picture.above.append(Element(.frame, .rect(box, corner: 0), .solid(frame)))
      }
    }
    // Twice as wide as it shows: the outer half falls outside the window.
    var border = Element(.frame, outline, .solid(frame))
    border.stroke = bar * 2
    picture.above.append(border)
    picture.mask = outline
    return picture
  }

  /// The same view behind a whole page, with no frame, laid out like the person's own. It says nothing
  /// more than the small one does, and stands as still.
  public func friend(
    _ window: FriendWindow, now: Date, sky: SkyPlace, behind placement: Placement
  ) -> Picture {
    let spec = WindowSpec.named(window.look.window)
    return compose(
      spec, Self.moment(window), Stage(placement, spec: spec), placement,
      Occasion(now: now, span: nil, place: sky, moves: false, light: window.lightIsOn))
  }

  private static func moment(_ window: FriendWindow) -> Moment {
    switch window.hour {
    case .morning: Moment(.dawn)
    case .day: Moment(.day)
    case .evening: Moment(.eve)
    case .night: Moment(.lock)
    }
  }

  static func frameTint(_ frame: WindowLook.Frame) -> Tint {
    switch frame {
    case .night: Tint("#2f3750")
    case .white: Tint("#dfe5f2")
    case .wood: Tint("#9a7450")
    case .blue: Tint("#5876b8")
    case .red: Tint("#9c4a40")
    case .green: Tint("#4d7564")
    }
  }

  static func outline(_ shape: WindowLook.Shape, width: Double, height: Double) -> Outline {
    let box = Box(x: 0, y: 0, width: width, height: height)
    switch shape {
    case .plain, .panes: return .rect(box, corner: 4)
    case .round: return .ellipse(box)
    case .arch:
      let r = width / 2
      let c = r * 0.5522847498
      return .path([
        .move(Point(0, r)), .curve(Point(0, r - c), Point(r - c, 0), Point(r, 0)),
        .curve(Point(r + c, 0), Point(width, r - c), Point(width, r)),
        .line(Point(width, height - 4)),
        .curve(Point(width, height - 2), Point(width - 2, height), Point(width - 4, height)),
        .line(Point(4, height)),
        .curve(Point(2, height), Point(0, height - 2), Point(0, height - 4)), .close,
      ])
    }
  }
}
