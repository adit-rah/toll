#if canImport(SwiftUI)
  import Look
  import SwiftUI
  import WidgetRules

  /// The wide one on the Lock Screen: a small line and the time under it. iPhone draws it in one
  /// color of its own.
  public struct LockRectangle: View {
    private let card: WidgetCard

    public init(_ card: WidgetCard) {
      self.card = card
    }

    public var body: some View {
      // At a large size of text the sentences may not fit the place. Then they're set at the usual
      // size, and none is cut off.
      ViewThatFits(in: .vertical) {
        lines
        lines.dynamicTypeSize(...DynamicTypeSize.large)
      }
      .minimumScaleFactor(SmallSky.leastScale)
      // The Lock Screen's place is small and fixed. VoiceOver has all the words.
      .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(card.voice)
    }

    private var lines: some View {
      VStack(alignment: .leading, spacing: 0) {
        if let lead = card.lead {
          HStack(spacing: Metrics.Space.tight) {
            if card.padlock { Image(systemName: "lock.fill").accessibilityHidden(true) }
            Text(lead)
          }
          .font(.caption)
          .lineLimit(card.big == nil ? 2 : 1)
        }
        if let big = card.big { Text(big).font(.title3.bold()).lineLimit(1) }
        if card.big == nil, let note = card.note { Text(note).font(.caption) }
      }
    }
  }

  /// The round one: the lock's time with a padlock, in a ring while the lock is still to come.
  public struct LockCircle: View {
    private let face: CircleFace
    private let voice: String

    public init(_ face: CircleFace, voice: String) {
      self.face = face
      self.voice = voice
    }

    public var body: some View {
      Group {
        switch face {
        case .locksAt(let time, let done):
          Gauge(value: done) {
            Image(systemName: "lock")
          } currentValueLabel: {
            Text(time)
          }
          .gaugeStyle(.accessoryCircular)
        case .lockedUntil(let time):
          VStack(spacing: 0) {
            Image(systemName: "lock.fill")
            Text(time).font(.headline)
          }
        case .wontLock: Image(systemName: "lock.slash").font(.title2)
        case .unknown: Image(systemName: "lock").font(.title2)
        }
      }
      .minimumScaleFactor(0.6)
      .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(voice)
    }
  }
#endif
