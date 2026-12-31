#if canImport(SwiftUI)
  import Look
  import Pages
  import SwiftUI

  /// The four pictures of the tabs, as lines in a square of 24.
  struct TabSign: View {
    let tab: Page.Tab

    private static let line = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)

    var body: some View {
      path.stroke(style: Self.line).frame(width: Metrics.Tabs.picture, height: Metrics.Tabs.picture)
        .accessibilityHidden(true)
    }

    /// For touch and hold, where iPhone takes only an image.
    var large: Image {
      let side = Metrics.Tabs.picture
      return Image(size: CGSize(width: side, height: side)) { [path] in
        $0.stroke(path, with: .foreground, style: Self.line)
      }
      .renderingMode(.template)
    }

    private var path: Path {
      switch tab {
      case .tonight: Self.tonight
      case .sleep: Self.moon
      case .friends: Self.friends
      case .settings: Self.settings
      }
    }

    /// A window over its sill.
    private static var tonight: Path {
      Path {
        $0.addRoundedRect(
          in: CGRect(x: 8, y: 3, width: 8, height: 12), cornerSize: CGSize(width: 2, height: 2))
        $0.addLines([CGPoint(x: 3, y: 19), CGPoint(x: 21, y: 19)])
      }
    }

    private static var moon: Path {
      Path {
        $0.addRelativeArc(
          center: CGPoint(x: 11.824, y: 12.176), radius: 8.5, startAngle: .degrees(15.87),
          delta: .degrees(238.26))
        $0.addRelativeArc(
          center: CGPoint(x: 14.75, y: 9.25), radius: 7.425, startAngle: .degrees(225),
          delta: .degrees(-180))
        $0.closeSubpath()
      }
    }

    private static var friends: Path {
      Path {
        $0.addEllipse(in: around(9, 8, 3.4))
        $0.move(to: CGPoint(x: 2.5, y: 19.5))
        $0.addCurve(
          to: CGPoint(x: 9, y: 13.5), control1: CGPoint(x: 2.5, y: 15.9),
          control2: CGPoint(x: 5.3, y: 13.5))
        $0.addCurve(
          to: CGPoint(x: 15.5, y: 19.5), control1: CGPoint(x: 12.7, y: 13.5),
          control2: CGPoint(x: 15.5, y: 15.9))
        $0.move(to: CGPoint(x: 15.5, y: 5))
        $0.addRelativeArc(
          center: CGPoint(x: 14.706, y: 8.1), radius: 3.2, startAngle: .degrees(-75.6),
          delta: .degrees(151.2))
        $0.move(to: CGPoint(x: 18, y: 14.2))
        $0.addCurve(
          to: CGPoint(x: 21.5, y: 19.5), control1: CGPoint(x: 20.2, y: 15),
          control2: CGPoint(x: 21.5, y: 16.9))
      }
    }

    private static var settings: Path {
      Path {
        for (y, from, to) in [(8.0, 3.0, 12.0), (8, 18, 21), (16, 3, 6), (16, 12, 21)] {
          $0.addLines([CGPoint(x: from, y: y), CGPoint(x: to, y: y)])
        }
        $0.addEllipse(in: around(15, 8, 2.6))
        $0.addEllipse(in: around(9, 16, 2.6))
      }
    }

    private static func around(_ x: Double, _ y: Double, _ radius: Double) -> CGRect {
      CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
    }
  }
#endif
