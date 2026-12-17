import SwiftUI
import TollCore
import TollUI

/// Tonight's sky drawn: the hour's gradient with Your sky's dust, the nebula over it, then the
/// stars. In the sky's own points, from the top of the screen; `clear` comes in Tonight's points,
/// from just under the status bar.
struct TonightSkyArt: View {
  let sky: TonightSky
  let light: TonightSky.Light
  let screen: CGFloat
  let statusBar: CGFloat
  let clear: [CGRect]
  let moves: Bool
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let palette = TonightSkyColor.palette(sky, light: light, dark: scheme == .dark)
    let held = clear.map { $0.offsetBy(dx: 0, dy: statusBar) }
    GeometryReader { proxy in
      ZStack(alignment: .topLeading) {
        TonightSkyGround(
          palette: palette, dust: scheme == .dark && !sky.black, screen: screen,
          statusBar: statusBar, clear: clear)
        if !palette.clouds.isEmpty && sky.nebula {
          TonightNebulaView(clouds: palette.clouds, size: proxy.size, screen: screen, moves: moves)
            .mask { TonightNebulaMask(clear: held) }
        }
        TonightStars(sky: sky, light: light, statusBar: statusBar, clear: clear)
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

/// The gradient, holding before Your sky's horizon and giving way to the page, and in Dark Your
/// sky's dust where it lies on Your sleep (its top 45%), kept from text and faded with the sky. The
/// black night sky (D166) has no dust.
private struct TonightSkyGround: View {
  let palette: TonightSkyColor.Palette
  let dust: Bool
  let screen: CGFloat
  let statusBar: CGFloat
  let clear: [CGRect]

  var body: some View {
    Canvas { context, size in
      let share = size.height / max(1, screen)
      var stops = palette.stops.map { Gradient.Stop(color: $0.colour, location: $0.at / share) }
      if palette.reach == nil {
        if let last = palette.stops.last {
          stops.append(.init(color: last.colour, location: TonightSkyColor.holdsTo / share))
        }
        stops.append(.init(color: TollColor.bg, location: 1))
      }
      context.fill(
        Path(CGRect(origin: .zero, size: size)),
        with: .linearGradient(
          Gradient(stops: stops), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
      guard dust else { return }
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
  }
}

/// The nebula (D145): a few soft clouds drawn once each and moved, not redrawn, at a low frame
/// rate while `moves`; otherwise the timeline is paused and they hold where they are. Their own
/// clock stands while they hold, so Tonight redrawn every minute through a lock (D155) doesn't
/// nudge them, and they go on from there when they move again.
private struct TonightNebulaView: View {
  let clouds: [TonightSkyColor.Cloud]
  let size: CGSize
  let screen: CGFloat
  let moves: Bool
  @State private var clock = TonightNebula.Clock()

  var body: some View {
    let config = TollConfig.defaults
    TimelineView(
      .animation(minimumInterval: 1 / config.sky.tonightNebulaFrameRate, paused: !moves)
    ) { context in
      let seconds = clock.seconds(at: context.date)
      ZStack(alignment: .topLeading) {
        ForEach(clouds.indices, id: \.self) { index in
          let cloud = clouds[index]
          let drift = TonightNebula.drift(seconds: seconds, phase: cloud.phase, config: config)
          let r = cloud.radius * size.width
          Circle()
            .fill(
              RadialGradient(
                colors: [
                  cloud.colour.opacity(cloud.opacity), cloud.colour.opacity(cloud.opacity * 0.4),
                  cloud.colour.opacity(0),
                ], center: .center, startRadius: 0, endRadius: r)
            )
            .frame(width: r * 2, height: r * 2)
            .drawingGroup()
            .offset(
              x: cloud.x * size.width - r + CGFloat(drift.x),
              y: cloud.y * screen - r + CGFloat(drift.y))
        }
      }
      .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
    .onChange(of: moves, initial: true) { _, moves in clock.set(moving: moves, at: .now) }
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
