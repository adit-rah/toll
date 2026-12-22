import SwiftUI
import TollCore
import TollUI

/// Tonight's sky drawn: the hour's gradient, the nebula kept from text, Your sky's dust, then stars.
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
  @State private var tilt = SkyTiltModel()
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let depths = TollConfig.defaults.sky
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
            TiltedLayer(
              points: depths.tonightTiltDust, model: tilt,
              content: TonightDustLayer(screen: screen, statusBar: statusBar, clear: clear))
          }
        }
        TiltedLayer(
          points: depths.tonightTiltFaint, model: tilt, content: stars(glowing: false))
        TiltedLayer(
          points: depths.tonightTiltBright, model: tilt, content: stars(glowing: true))
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .task(id: moves) { await tilt.follow(moves) }
  }

  private func stars(glowing: Bool) -> TonightStars {
    TonightStars(sky: sky, light: light, statusBar: statusBar, clear: clear, glowing: glowing)
  }
}

/// The hour's gradient, drawn by a shader so it can be dithered: dark gradients show bands on OLED
/// without it. The plain `Canvas` gradient beneath stands in where shaders can't run.
private struct TonightSkyShaderGround: View {
  let palette: TonightSkyColor.Palette
  let screen: CGFloat

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let share = size.height / max(1, screen)
      let holdsAt = min(1, TonightSkyColor.holdsTo / max(0.01, share))
      let s0 = palette.stops.first?.colour ?? TollColor.bg
      let s1 = palette.stops.count > 1 ? palette.stops[1].colour : s0
      let s2 = palette.stops.last?.colour ?? s1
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
          size: size, holdsTo: holdsAt, ditherStrength: 1.0,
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

  var body: some View {
    let room = CGFloat(TollConfig.defaults.sky.tonightTiltDust)
    Canvas { context, canvas in
      context.translateBy(x: room, y: 0)
      let size = CGSize(width: canvas.width - room * 2, height: canvas.height)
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
    .padding(.horizontal, -room)
  }
}

/// The nebula (D145): one soft cloud, drawn once by its shader and then moved, not redrawn, at a low
/// frame rate while `moves`. Otherwise its clock stands, so Tonight redrawn every minute through a
/// lock (D155) doesn't nudge it, and it goes on from there when it moves again.
private struct TonightNebulaView: View {
  let cloud: TonightSkyColor.Cloud
  let size: CGSize
  let moves: Bool
  @State private var clock = TonightNebula.Clock()

  var body: some View {
    let config = TollConfig.defaults
    // Room for the drift, so the cloud's own edges never come into view.
    let inset = CGFloat(config.sky.tonightNebulaDrift.rounded(.up))
    TimelineView(
      .animation(minimumInterval: 1 / config.sky.tonightNebulaFrameRate, paused: !moves)
    ) { context in
      let drift = TonightNebula.drift(
        seconds: clock.seconds(at: context.date), phase: cloud.phase, config: config)
      TonightNebulaCloud(cloud: cloud, size: size, inset: inset)
        .equatable()
        .offset(x: CGFloat(drift.x) - inset, y: CGFloat(drift.y) - inset)
    }
    .frame(width: size.width, height: size.height, alignment: .topLeading)
    .onChange(of: moves, initial: true) { _, moves in clock.set(moving: moves, at: .now) }
  }
}

private struct TonightNebulaCloud: View, Equatable {
  let cloud: TonightSkyColor.Cloud
  let size: CGSize
  let inset: CGFloat

  var body: some View {
    Rectangle()
      .fill(.white)
      .colorEffect(
        DuskShader.tonightNebula(
          size: size, inset: inset, center: CGPoint(x: cloud.x, y: cloud.y),
          strength: Float(cloud.opacity), color: cloud.colour)
      )
      .frame(width: size.width + inset * 2, height: size.height + inset * 2)
      .drawingGroup()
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
