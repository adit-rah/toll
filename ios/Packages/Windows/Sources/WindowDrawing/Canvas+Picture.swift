#if canImport(SwiftUI)
  import SwiftUI
  import WindowEngine

  extension Tint {
    func color(_ opacity: Double = 1) -> Color {
      Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
  }

  extension Box {
    var rect: CGRect { CGRect(x: x, y: y, width: width, height: height) }

    init(_ rect: CGRect) {
      self.init(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height)
    }
  }

  extension Outline {
    var shape: Path {
      switch self {
      case .rect(let box, let corner):
        Path(roundedRect: box.rect, cornerRadius: corner, style: .circular)
      case .ellipse(let box): Path(ellipseIn: box.rect)
      case .path(let steps):
        Path { path in
          for step in steps {
            switch step {
            case .move(let p): path.move(to: CGPoint(x: p.x, y: p.y))
            case .line(let p): path.addLine(to: CGPoint(x: p.x, y: p.y))
            case .curve(let a, let b, let p):
              path.addCurve(
                to: CGPoint(x: p.x, y: p.y), control1: CGPoint(x: a.x, y: a.y),
                control2: CGPoint(x: b.x, y: b.y))
            case .close: path.closeSubpath()
            }
          }
        }
      }
    }
  }

  private func gradient(_ stops: [Stop]) -> Gradient {
    Gradient(stops: stops.map { .init(color: $0.tint.color($0.opacity), location: $0.at) })
  }

  extension GraphicsContext {
    func draw(_ element: Element) {
      var context = self
      let box = element.outline.bounds
      var path = element.outline.shape
      if let clip = element.clip { context.clip(to: Path(clip.rect)) }
      if let hole = element.hole { context.clip(to: Path(hole.rect), options: .inverse) }
      if let fade = element.fadeRight {
        context.clipToLayer { layer in
          layer.fill(
            Path(box.rect),
            with: .linearGradient(
              Gradient(stops: [
                .init(color: .black, location: 0), .init(color: .black, location: fade),
                .init(color: .clear, location: 1),
              ]),
              startPoint: CGPoint(x: box.x, y: box.y), endPoint: CGPoint(x: box.maxX, y: box.y)))
        }
      }
      // What's under it is taken out first, then it's painted. The copy blend also clears points
      // around a shape, which emptied the opening of a frame and the light in it.
      if element.replaces {
        var cut = context
        cut.blendMode = .destinationOut
        if let width = element.stroke {
          cut.stroke(path, with: .color(.black), style: .rounded(width))
        } else {
          cut.fill(path, with: .color(.black))
        }
      }
      context.opacity = element.opacity

      let shading: Shading
      switch element.paint {
      case .solid(let tint): shading = .color(tint.color())
      case .vertical(let stops):
        shading = .linearGradient(
          gradient(stops), startPoint: CGPoint(x: box.x, y: box.y),
          endPoint: CGPoint(x: box.x, y: box.maxY))
      case .radial(let stops):
        // A circle of radius 1, stretched to the shape's bounds.
        guard box.width > 0, box.height > 0 else { return }
        let stretch = CGAffineTransform(translationX: box.midX, y: box.midY)
          .scaledBy(x: box.width / 2, y: box.height / 2)
        path = path.applying(stretch.inverted())
        context.concatenate(stretch)
        shading = .radialGradient(gradient(stops), center: .zero, startRadius: 0, endRadius: 1)
      }
      if let width = element.stroke {
        context.stroke(path, with: shading, style: .rounded(width))
      } else {
        context.fill(path, with: shading)
      }
    }
  }

  extension StrokeStyle {
    fileprivate static func rounded(_ width: Double) -> StrokeStyle {
      StrokeStyle(lineWidth: width, lineCap: .round)
    }
  }

  /// Some of a picture's shapes, drawn once, and again only when one of them has changed.
  struct Shapes: View, Equatable {
    let elements: [Element]
    let mask: Outline?
    /// Where this canvas sits in the picture.
    var origin = CGPoint.zero

    var body: some View {
      Canvas { context, _ in
        context.translateBy(x: -origin.x, y: -origin.y)
        if let mask { context.clip(to: mask.shape) }
        for element in elements { context.draw(element) }
      }
    }
  }

  /// The paper grain over a picture.
  struct GrainOverlay: View {
    let strength: Double

    private static let tile: CGImage? = {
      guard let data = CGDataProvider(data: Data(Grain.grays) as CFData) else { return nil }
      return CGImage(
        width: Grain.side, height: Grain.side, bitsPerComponent: 8, bitsPerPixel: 8,
        bytesPerRow: Grain.side, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [],
        provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }()

    var body: some View {
      if strength > 0, let tile = GrainOverlay.tile {
        Image(decorative: tile, scale: 1)
          .resizable(resizingMode: .tile)
          .opacity(strength)
          .blendMode(.overlay)
          .allowsHitTesting(false)
      }
    }
  }
#endif
