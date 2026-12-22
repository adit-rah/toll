import SwiftUI
import TollCore
import TollUI

/// The picture a landmark shares (D79), a 1080 × 1920 astronomical print made on the phone: the
/// upgraded sky full bleed in evening dusk light with subtle celestial coordinate arcs, moon,
/// named constellations, horizon, editorial footer hairline, count, date, and wide-tracked Dusk
/// wordmark. Always over dark land so every copy is identical.
struct SkyPoster: View {
  let landmark: Sky.Landmark

  static let size = CGSize(width: 360, height: 640)
  /// The small wordmark: 13 pt semibold capitals, spaced wide.
  static let wordmark = TollType(
    size: 13, lineHeight: 16, weight: .semibold, style: .footnote, tracking: 2.6, uppercase: true)

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ZStack {
        SkyScene(
          drawing: landmark.sky, light: .evening, moon: landmark.moon,
          moonInset: CGSize(width: 48, height: 64), moonRadius: 12,
          field: EdgeInsets(top: 96, leading: 24, bottom: 70, trailing: 24), horizon: 72
        )
        CelestialArcs()
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
      .frame(height: 470)
      VStack(alignment: .leading, spacing: 0) {
        LinearGradient(
          colors: [
            TollColor.accent.opacity(0.28),
            TollColor.separator.opacity(0.45),
            .clear,
          ],
          startPoint: .leading, endPoint: .trailing
        )
        .frame(height: 1)
        .padding(.bottom, 18)
        HStack(spacing: 10) {
          Image(symbol: .sleep).font(.system(size: 20, weight: .medium))
            .foregroundStyle(TollColor.accent)
          Text(landmark.number).tollType(.sheetTitle, TollColor.label)
        }
        if let date = landmark.date {
          Text(date).tollType(.detail, TollColor.label2)
            .padding(.top, 6)
        }
        Spacer(minLength: 0)
        HStack(spacing: 8) {
          Image(symbol: .sleep)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(TollColor.accent.opacity(0.85))
          Text(Copy.Sky.wordmark).tollType(Self.wordmark, TollColor.label2)
        }
      }
      .padding(.horizontal, 28)
      .padding(.top, 4)
      .padding(.bottom, 30)
    }
    .frame(width: Self.size.width, height: Self.size.height)
    .background(TollColor.bg)
    .environment(\.colorScheme, .dark)
    .environment(\.dynamicTypeSize, .large)
  }
}

/// Two whisper-faint declination arcs across the upper sky, evoking an observatory star chart.
private struct CelestialArcs: View {
  var body: some View {
    Canvas { context, size in
      let center = CGPoint(x: size.width * 0.5, y: size.height * 1.42)
      let color = SkyColor.dust.opacity(0.07)
      for factor in [1.18, 1.34] as [CGFloat] {
        let radius = size.height * factor
        let rect = CGRect(
          x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.stroke(Path(ellipseIn: rect), with: .color(color), lineWidth: 0.5)
      }
    }
  }
}

/// Shares the landmark's poster through the system share sheet, once it's made. The picture is
/// drawn here on the phone; nothing leaves unless the person sends it.
struct SkyShare: View {
  let landmark: Sky.Landmark
  @State private var picture: Image?

  var body: some View {
    Color.clear
      .frame(width: TollSpacing.minTapTarget, height: TollSpacing.minTapTarget)
      .overlay {
        if let picture {
          ShareLink(
            item: picture, preview: SharePreview(Copy.Sky.title, image: picture)
          ) {
            Image(symbol: .share).unredacted()
              .font(.system(size: 17, weight: .medium))
              .foregroundStyle(TollColor.accent)
              .frame(minWidth: TollSpacing.minTapTarget, minHeight: TollSpacing.minTapTarget)
          }
          .accessibilityLabel(Copy.Sky.share)
        }
      }
      .task(id: landmark) { picture = render() }
  }

  private func render() -> Image? {
    let renderer = ImageRenderer(content: SkyPoster(landmark: landmark))
    renderer.scale = 3
    return renderer.uiImage.map { Image(uiImage: $0) }
  }
}
