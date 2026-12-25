import Foundation
import WindowEngine

/// A picture as SVG, to look at it beside its design on a machine with no iPhone. Run the tests with
/// WINDOWS_SVG_OUT=<folder> to have them written. Never in the app.
enum SVG {
  static func write(_ picture: Picture, at seconds: Double, width: Double, height: Double) -> String
  {
    var definitions = ""
    var body = ""
    var count = 0
    func hex(_ t: Tint) -> String {
      let part = { (v: Double) in Int((v * 255).rounded()) }
      return String(format: "#%02x%02x%02x", part(t.red), part(t.green), part(t.blue))
    }
    func number(_ v: Double) -> String { String(format: "%.2f", v) }
    func shape(_ outline: Outline, _ attributes: String) -> String {
      switch outline {
      case .rect(let b, let corner):
        return "<rect x=\"\(number(b.x))\" y=\"\(number(b.y))\" width=\"\(number(b.width))\" "
          + "height=\"\(number(b.height))\" rx=\"\(number(corner))\" \(attributes)/>"
      case .ellipse(let b):
        return "<ellipse cx=\"\(number(b.midX))\" cy=\"\(number(b.midY))\" "
          + "rx=\"\(number(b.width / 2))\" ry=\"\(number(b.height / 2))\" \(attributes)/>"
      case .path(let steps):
        let d = steps.map { step in
          switch step {
          case .move(let p): "M\(number(p.x)) \(number(p.y))"
          case .line(let p): "L\(number(p.x)) \(number(p.y))"
          case .curve(let a, let b, let p):
            "C\(number(a.x)) \(number(a.y)) \(number(b.x)) \(number(b.y)) \(number(p.x)) \(number(p.y))"
          case .close: "Z"
          }
        }.joined()
        return "<path d=\"\(d)\" \(attributes)/>"
      }
    }
    func stops(_ list: [Stop]) -> String {
      list.map {
        "<stop offset=\"\($0.at)\" stop-color=\"\(hex($0.tint))\" stop-opacity=\"\($0.opacity)\"/>"
      }.joined()
    }
    for element in picture.elements(at: seconds) {
      count += 1
      let id = "e\(count)"
      let fill: String
      switch element.paint {
      case .solid(let t): fill = hex(t)
      case .vertical(let list):
        definitions +=
          "<linearGradient id=\"\(id)\" x1=\"0\" y1=\"0\" x2=\"0\" y2=\"1\">\(stops(list))</linearGradient>"
        fill = "url(#\(id))"
      case .radial(let list):
        definitions += "<radialGradient id=\"\(id)\">\(stops(list))</radialGradient>"
        fill = "url(#\(id))"
      }
      var attributes =
        element.stroke.map {
          "fill=\"none\" stroke=\"\(fill)\" stroke-width=\"\($0)\" stroke-linecap=\"round\""
        } ?? "fill=\"\(fill)\""
      attributes += " opacity=\"\(number(element.opacity))\""
      var drawn = shape(element.outline, attributes)
      let all = "M-9 -9H\(width + 9)V\(height + 9)H-9z"
      if let clip = element.clip {
        definitions += "<clipPath id=\"\(id)c\">\(shape(.rect(clip, corner: 0), ""))</clipPath>"
        drawn = "<g clip-path=\"url(#\(id)c)\">\(drawn)</g>"
      }
      if let hole = element.hole {
        definitions +=
          "<clipPath id=\"\(id)h\"><path clip-rule=\"evenodd\" d=\"\(all)M\(hole.x) \(hole.y)H\(hole.maxX)V\(hole.maxY)H\(hole.x)z\"/></clipPath>"
        drawn = "<g clip-path=\"url(#\(id)h)\">\(drawn)</g>"
      }
      if let fade = element.fadeRight {
        let b = element.outline.bounds
        definitions +=
          "<linearGradient id=\"\(id)f\"><stop offset=\"\(fade)\" stop-color=\"#fff\"/><stop offset=\"1\" stop-color=\"#000\"/></linearGradient>"
          + "<mask id=\"\(id)m\">\(shape(.rect(b, corner: 0), "fill=\"url(#\(id)f)\""))</mask>"
        drawn = "<g mask=\"url(#\(id)m)\">\(drawn)</g>"
      }
      if element.replaces {
        definitions +=
          "<mask id=\"\(id)r\" maskUnits=\"userSpaceOnUse\"><rect x=\"0\" y=\"0\" width=\"\(width)\" height=\"\(height)\" fill=\"#fff\"/>\(shape(element.outline, "fill=\"#000\""))</mask>"
        body = "<g mask=\"url(#\(id)r)\">\(body)</g>"
      }
      body += drawn
    }
    if let mask = picture.mask {
      definitions += "<clipPath id=\"mask\">\(shape(mask, ""))</clipPath>"
      body = "<g clip-path=\"url(#mask)\">\(body)</g>"
    }
    return
      "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"\(width)\" height=\"\(height)\" viewBox=\"0 0 \(width) \(height)\"><defs>\(definitions)</defs>\(body)</svg>"
  }
}
