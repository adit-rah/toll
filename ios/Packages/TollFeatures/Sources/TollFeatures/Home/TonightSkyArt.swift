import SwiftUI
import TollCore
import TollUI

/// Tonight's sky drawn: the GPU-rendered twilight gradient with IGN dithering and curved horizon
/// scatter, organic domain-warped FBM wisps masked around text, Your sky's dust, and optical stars.
/// In the sky's own points, from the top of the screen; `clear` comes in Tonight's points, from just
/// under the status bar.
struct TonightSkyArt: View {
  let sky: TonightSky
  let palette: TonightSkyColor.Palette
  let light: TonightSky.Light
  let screen: CGFloat
  let statusBar: CGFloat
  let clear: [CGRect]
  let moves: Bool
  @Environment(\.colorScheme) private var scheme
  @Environment(\.night) private var isNight
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let held = clear.map { $0.offsetBy(dx: 0, dy: statusBar) }
    GeometryReader { proxy in
      ZStack(alignment: .topLeading) {
        if sky.black {
          Color.black
        } else {
          TonightSkyShaderGround(palette: palette, screen: screen)
          if !palette.clouds.isEmpty && sky.nebula, let cloud = palette.clouds.first {
            TonightNebulaView(cloud: cloud, size: proxy.size, moves: moves)
              .mask { TonightNebulaMask(clear: held) }
          }
          if scheme == .dark {
            TonightDustLayer(
              screen: screen, statusBar: statusBar, clear: clear,
              parallax: !isNight && !reduceMotion)
          }
        }
        TonightStars(
          sky: sky, light: light, statusBar: statusBar, clear: clear,
          parallax: !isNight && !reduceMotion && !sky.black)
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

/// Tonight's twilight gradient rendered via Metal with smooth Hermite easing, curved horizon
/// scatter, and TPDF Interleaved Gradient Noise dithering to eliminate 8-bit OLED banding. A plain
/// `Canvas` gradient sits beneath as a fallback for software renderers.
private struct TonightSkyShaderGround: View {
  let palette: TonightSkyColor.Palette
  let screen: CGFloat
  @Environment(\.tiltSource) private var tiltSource

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let share = size.height / max(1, screen)
      let holdsAt = min(1, TonightSkyColor.holdsTo / max(0.01, share))
      let s0 = palette.stops.first?.colour ?? TollColor.bg
      let s1 = palette.stops.count > 1 ? palette.stops[1].colour : s0
      let s2 = palette.stops.last?.colour ?? s1
      let tilt = CGPoint(x: tiltSource?.x ?? 0, y: tiltSource?.y ?? 0)
      Canvas { context, canvasSize in
        var stops = palette.stops.map { Gradient.Stop(color: $0.colour, location: $0.at / share) }
        if let last = palette.stops.last {
          stops.append(.init(color: last.colour, location: holdsAt))
        }
        stops.append(.init(color: TollColor.bg, location: 1))
        context.fill(
          Path(CGRect(origin: .zero, size: canvasSize)),
          with: .linearGradient(
            Gradient(stops: stops), startPoint: .zero,
            endPoint: CGPoint(x: 0, y: canvasSize.height)))
      }
      .colorEffect(
        DuskShader.tonightSky(
          size: size, holdsTo: holdsAt, tilt: tilt, ditherStrength: 1.0,
          stop0: s0, stop1: s1, stop2: s2, background: TollColor.bg,
          horizonGlow: palette.horizonGlow))
    }
  }
}

/// Your sky's faint dust motes positioned over Tonight's upper 45%, kept clear of text and faded
/// seamlessly into the page background.
private struct TonightDustLayer: View {
  let screen: CGFloat
  let statusBar: CGFloat
  let clear: [CGRect]
  let parallax: Bool
  @Environment(\.tiltSource) private var tiltSource

  var body: some View {
    Canvas { context, size in
      let field = CGSize(width: size.width, height: screen * 0.45)
      let boxes = clear.map {
        TonightSky.Box(
          x: Double($0.minX), y: Double($0.minY + statusBar), width: Double($0.width),
          height: Double($0.height))
      }
      let dust = SkyDust.motes.map {
        TonightSky.Star(x: $0.x, y: $0.y, radius: $0.size, brightness: $0.brightness)
      }
      for mote in TonightSky.clear(
        dust, width: Double(field.width), height: Double(field.height), of: boxes)
      {
        let point = CGPoint(x: CGFloat(mote.x) * field.width, y: CGFloat(mote.y) * field.height)
        guard point.y > statusBar else { continue }
        let r = CGFloat(mote.radius)
        context.fill(
          Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r, width: r * 2, height: r * 2)),
          with: .color(
            TonightSkyColor.star.opacity(
              mote.brightness * TonightStars.fade(point.y / size.height))))
      }
    }
    .offset(
      x: parallax ? CGFloat((tiltSource?.x ?? 0) * 1.5) : 0,
      y: parallax ? CGFloat((tiltSource?.y ?? 0) * 1.0) : 0)
  }
}

/// Organic domain-warped FBM twilight wisps driven by Metal at 20 fps while `moves`. When paused
/// (locked, Night, Reduce Motion, Low Power Mode, off-screen), the clock freezes cleanly so redraws
/// never nudge the cloud.
private struct TonightNebulaView: View {
  let cloud: TonightSkyColor.Cloud
  let size: CGSize
  let moves: Bool
  @State private var clock = TonightNebula.Clock()
  @Environment(\.tiltSource) private var tiltSource

  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !moves)) { context in
      let seconds = clock.seconds(at: context.date)
      let tilt = CGPoint(x: tiltSource?.x ?? 0, y: tiltSource?.y ?? 0)
      Rectangle()
        .fill(.white)
        .frame(width: size.width, height: size.height)
        .colorEffect(
          DuskShader.tonightNebula(
            size: size, time: seconds, tilt: tilt, strength: Float(cloud.opacity),
            color: cloud.colour))
    }
    .onChange(of: moves, initial: true) { _, moving in clock.set(moving: moving, at: .now) }
  }
}

/// Where the nebula may show: all of the sky down to where it holds, fading with it into the page,
/// and thinning to nothing around each word and control, so its colour never sits behind text.
private struct TonightNebulaMask: View {
  let clear: [CGRect]

  var body: some View {
    Canvas { context, size in
      context.fill(
        Path(CGRect(origin: .zero, size: size)),
        with: .linearGradient(
          Gradient(stops: [
            .init(color: .white, location: 0), .init(color: .white, location: 0.6),
            .init(color: .white.opacity(0), location: 1),
          ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
      context.blendMode = .destinationOut
      context.drawLayer { holes in
        holes.addFilter(.blur(radius: 14))
        for rect in clear {
          holes.fill(
            Path(roundedRect: rect.insetBy(dx: -22, dy: -22), cornerRadius: 24),
            with: .color(.white))
        }
      }
    }
  }
}
