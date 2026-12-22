import SwiftUI
import TollCore
import TollUI

/// Tonight's strip of the whole day (D75), at the bottom like a horizon (D64): from the night's end
/// to the same time tomorrow on an 8 pt track. The night is the tall amber bar with its moon; every
/// other block is a shorter grey bar with its kind's glyph, so the two differ by height and symbol
/// as well as colour. A 2 pt line marks now. Each segment is a button at least 44 pt wide; a tap
/// opens its snippet in a popover, Apple's own presentation (design §2.5).
struct DayStrip: View {
  let timeline: DayTimeline
  let openBlock: (BlockID) -> Void
  /// Demo renders open on this segment's snippet: a block, or "lastNight" (docs/renders.md).
  var initial: String?
  @State private var selected: Int?
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.night) private var isNight
  @Environment(\.colorScheme) private var scheme
  @Environment(\.displayScale) private var displayScale

  static let nightHeight: CGFloat = 24
  static let dayHeight: CGFloat = 14

  var body: some View {
    VStack(spacing: 6) {
      GeometryReader { proxy in
        let width = proxy.size.width
        let targets = timeline.targets(
          minimum: width > 0 ? TollSpacing.minTapTarget / width : 1)
        ZStack(alignment: .topLeading) {
          // Recessed chronometer track with hairline edge.
          RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(TollColor.surfaceRaised)
            .overlay(
              RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(
                  TollColor.separator.opacity(isNight ? 0.55 : 0.75),
                  lineWidth: 1 / displayScale)
            )
            .frame(width: width, height: 8)
            .offset(y: (Self.nightHeight - 8) / 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(timeline.summary ?? "")
            .accessibilityHidden(timeline.summary == nil)
            .accessibilitySortPriority(1)
          // The night last, so it sits over any block whose hours run into it.
          ForEach(timeline.segments.filter { !$0.isNight } + timeline.segments.filter(\.isNight)) {
            segment in
            // Last night is where it ended, at the start: wide enough for its moon.
            let barWidth = max(
              segment.lastNight == nil ? 6 : 22, width * (segment.end - segment.start))
            let height = segment.isNight ? Self.nightHeight : Self.dayHeight
            SegmentBar(segment: segment, width: barWidth)
              .frame(width: barWidth, height: height)
              .offset(x: width * segment.start, y: (Self.nightHeight - height) / 2)
              .accessibilityHidden(true)
          }
          now(width)
          ForEach(targets.indices, id: \.self) { index in
            target(targets[index], index: index, width: width)
          }
        }
        .task {
          guard let initial, selected == nil else { return }
          // After the first frame: a popover asked for before the screen is up doesn't show.
          try? await Task.sleep(for: .milliseconds(800))
          selected = targets.firstIndex {
            $0.segments.contains { timeline.segments[$0].key == initial }
          }
        }
      }
      .frame(height: Self.nightHeight)
      .padding(.top, 28)
      HourMarks(hours: timeline.hours)
    }
    .tollChartTypeLimit()
    .accessibilityElement(children: .contain)
  }

  private func now(_ width: CGFloat) -> some View {
    let glow = !isNight && scheme == .dark
    let x = width * timeline.now
    return ZStack(alignment: .topLeading) {
      RoundedRectangle(cornerRadius: 1)
        .fill(TollColor.label)
        .frame(width: 2, height: Self.nightHeight + 10)
        .shadow(color: glow ? TollColor.label.opacity(0.35) : .clear, radius: 4)
        .offset(x: x - 1, y: -5)
      Circle()
        .fill(TollColor.label)
        .frame(width: 5, height: 5)
        .shadow(color: glow ? TollColor.label.opacity(0.45) : .clear, radius: 4)
        .offset(x: x - 2.5, y: -8)
      Text(Copy.Home.now)
        .tollType(TollType(size: 11, lineHeight: 14, weight: .semibold, style: .caption2))
        .foregroundStyle(TollColor.label)
        .fixedSize()
        .position(x: min(max(x, 14), width - 14), y: -19)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(timeline.nowLabel)
  }

  private func target(_ target: DayTimeline.Target, index: Int, width: CGFloat) -> some View {
    let segments = target.segments.map { timeline.segments[$0] }
    return Button {
      selected = index
    } label: {
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .fill(Color.clear)
        .frame(width: width * (target.end - target.start), height: TollSpacing.minTapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(StripTargetStyle())
    .accessibilityLabel(segments.map(\.spoken).joined(separator: "; "))
    .accessibilityHint(Copy.Strip.hint)
    .accessibilityIdentifier("strip.\(segments.first?.key ?? "")")
    .accessibilityActions {
      ForEach(segments.filter { $0.lastNight == nil }) { segment in
        Button(Copy.Strip.edit(segment.title)) { openBlock(segment.block) }
      }
    }
    .popover(
      isPresented: Binding(
        get: { selected == index }, set: { if !$0, selected == index { selected = nil } })
    ) {
      StripSnippet(segments: segments) { block in
        selected = nil
        openBlock(block)
      }
      .presentationCompactAdaptation(typeSize.isAccessibilitySize ? .sheet : .popover)
      .presentationDetents([.medium, .large])
      .presentationBackground(TollColor.sheet)
    }
    .offset(x: width * target.start, y: (Self.nightHeight - TollSpacing.minTapTarget) / 2)
  }
}

/// Shows where a tap landed: the hit area tints while pressed, with no motion.
private struct StripTargetStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.background(
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .fill(configuration.isPressed ? TollColor.separator : Color.clear))
  }
}

/// Every six hours on the clock, with crisp calibration tick marks centred above each label.
private struct HourMarks: View {
  let hours: [DayTimeline.Hour]

  var body: some View {
    GeometryReader { proxy in
      ZStack(alignment: .topLeading) {
        ForEach(hours.indices, id: \.self) { index in
          let x = proxy.size.width * hours[index].at
          Rectangle()
            .fill(TollColor.label3.opacity(0.7))
            .frame(width: 1, height: 4)
            .position(x: x, y: 2)
          Text(hours[index].label).fixedSize()
            .position(x: x, y: 13)
        }
      }
    }
    .frame(height: 20)
    .tollType(.micro, TollColor.label2)
    .accessibilityHidden(true)
  }
}
