import SwiftUI

/// The canvas's grouped card: `surface`, 18 pt corners, 16 pt sides, rows split by hairlines.
public struct Card<Content: View>: View {
  let content: Content

  public init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  public var body: some View {
    VStack(spacing: 0) {
      Group(subviews: content) { rows in
        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
          if index > 0 { Hairline() }
          // Each row its whole height: in the block editor at the largest sizes on an iPhone SE,
          // rows were given less and their words spilled over their neighbours (D139).
          row.fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .padding(.horizontal, TollSpacing.cardPadding)
    .tollSurface()
  }
}

/// A rounded square holding one SF Symbol. Amber on soft amber when it leads (Sleep, the block
/// that is on); grey on `surfaceRaised` otherwise.
public struct IconTile: View {
  let symbol: TollSymbol
  let size: TileSize
  let isAccent: Bool
  @ScaledMetric(relativeTo: .callout) private var scale: CGFloat = 1
  @Environment(\.colorScheme) private var scheme
  @Environment(\.night) private var isNight
  @Environment(\.displayScale) private var displayScale

  public init(_ symbol: TollSymbol, size: TileSize = .row, accent: Bool = true) {
    self.symbol = symbol
    self.size = size
    self.isAccent = accent
  }

  public var body: some View {
    let grow = min(scale, 1.5)
    let shape = RoundedRectangle(cornerRadius: size.radius * grow, style: .continuous)
    Image(symbol: symbol).unredacted()
      .font(.system(size: size.symbol * grow, weight: .medium))
      .foregroundStyle(isAccent ? TollColor.accent : TollColor.label2)
      .frame(width: size.side * grow, height: size.side * grow)
      .background(isAccent ? TollColor.accentSoft : TollColor.surfaceRaised, in: shape)
      .overlay {
        shape.strokeBorder(rim, lineWidth: 1 / displayScale)
      }
      .accessibilityHidden(true)
  }

  private var rim: LinearGradient {
    if isNight {
      return LinearGradient(
        colors: [
          (isAccent ? TollColor.accent : TollColor.separator).opacity(isAccent ? 0.24 : 0.5),
          .clear,
        ],
        startPoint: .top, endPoint: .bottom)
    }
    let dark = scheme == .dark
    let top: Color =
      isAccent
      ? TollColor.accent.opacity(dark ? 0.34 : 0.28)
      : Color.white.opacity(dark ? 0.14 : 0.72)
    let bottom: Color =
      dark ? Color.black.opacity(0.32) : TollColor.separator.opacity(0.55)
    return LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
  }
}

/// A card row: leading tile, a 16/21 medium title, an optional 13/18 detail 1 pt under it, and a
/// trailing view. The row is at least its `RowSize` tall and grows with its text; at accessibility
/// sizes the trailing view moves under the text rather than squeezing it.
public struct CardRow<Leading: View, Trailing: View>: View {
  let title: String
  let detail: String?
  let size: RowSize
  let leading: Leading
  let trailing: Trailing
  @Environment(\.dynamicTypeSize) private var typeSize

  public init(
    _ title: String, detail: String? = nil, size: RowSize = .regular,
    @ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing
  ) {
    self.title = title
    self.detail = detail
    self.size = size
    self.leading = leading()
    self.trailing = trailing()
  }

  public var body: some View {
    let layout =
      typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
      : AnyLayout(HStackLayout(spacing: TollSpacing.rowGap))
    layout {
      HStack(spacing: TollSpacing.rowGap) {
        leading
        RowText(title: title, detail: detail)
      }
      trailing
    }
    .padding(.vertical, 8)
    .frame(minHeight: size.minHeight)
    // Its whole height, whatever it's offered: as a button's label in the block editor, at the
    // largest sizes on an iPhone SE, the row was given its minimum and its words spilled over
    // the rows above and below (D139).
    .fixedSize(horizontal: false, vertical: true)
    .contentShape(Rectangle())
  }
}

extension CardRow where Trailing == EmptyView {
  public init(
    _ title: String, detail: String? = nil, size: RowSize = .regular,
    @ViewBuilder leading: () -> Leading
  ) {
    self.init(title, detail: detail, size: size, leading: leading) { EmptyView() }
  }
}

/// A row's title and detail, for rows whose title is not a plain string.
public struct RowText: View {
  let title: String
  let detail: String?
  var titleColor = TollColor.label

  public init(title: String, detail: String?, titleColor: Color = TollColor.label) {
    self.title = title
    self.detail = detail
    self.titleColor = titleColor
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(title).tollType(.rowTitle, titleColor)
      if let detail {
        Text(detail).tollType(.detail, TollColor.label2)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// The 8 × 14 chevron at the end of a row that opens something.
public struct Chevron: View {
  public init() {}

  public var body: some View {
    Image(symbol: .forward).unredacted()
      .tollGlyph(13, weight: .semibold)
      .foregroundStyle(TollColor.label3)
      .accessibilityHidden(true)
  }
}

/// A card holding one short fact: an optional 20 pt symbol, then 14/19 text (the canvas's notes: "Sleep is on
/// until 7:00 am…", over-limit lines).
public struct NoteCard<Accessory: View>: View {
  /// How bad the note's news is (#72, C7): the symbol and colour say it before the words do.
  public enum Severity: Sendable {
    /// A fact or a tip.
    case info
    /// Working, but less than asked: location While Using, a block waiting.
    case degraded
    /// Nothing can block, or what was asked was refused.
    case broken
  }

  let text: String
  let symbol: TollSymbol?
  let severity: Severity
  let accessory: Accessory

  public init(
    _ text: String, symbol: TollSymbol? = nil, severity: Severity = .info,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.text = text
    self.symbol = symbol ?? Self.defaultSymbol(severity)
    self.severity = severity
    self.accessory = accessory()
  }

  static func defaultSymbol(_ severity: Severity) -> TollSymbol? {
    switch severity {
    case .info: nil
    case .degraded: .degraded
    case .broken: .broken
    }
  }

  private var tint: Color { severity == .broken ? TollColor.warn : TollColor.label2 }

  public var body: some View {
    HStack(alignment: .top, spacing: 12) {
      if let symbol {
        Image(symbol: symbol).unredacted()
          .tollGlyph(17, weight: .medium)
          .foregroundStyle(tint)
          .frame(minWidth: 20, minHeight: 20)
          .accessibilityHidden(true)
      }
      VStack(alignment: .leading, spacing: 8) {
        Text(text).tollType(.note, TollColor.label).fixedSize(horizontal: false, vertical: true)
        accessory
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, TollSpacing.noteCardVertical)
    .padding(.horizontal, TollSpacing.cardPadding)
    .tollSurface(fill: severity == .broken ? TollColor.warnSoft : TollColor.surface)
  }
}

extension NoteCard where Accessory == EmptyView {
  public init(_ text: String, symbol: TollSymbol? = nil, severity: Severity = .info) {
    self.init(text, symbol: symbol, severity: severity) { EmptyView() }
  }
}

/// A quiet line under a card or a title: 13/18 in `label2`, inset 4 pt as the boards do.
public struct Footnote: View {
  let text: String
  let symbol: TollSymbol?
  let alignment: TextAlignment

  public init(_ text: String, symbol: TollSymbol? = nil, alignment: TextAlignment = .leading) {
    self.text = text
    self.symbol = symbol
    self.alignment = alignment
  }

  public var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      if let symbol {
        Image(symbol: symbol).unredacted().accessibilityHidden(true)
      }
      Text(text)
        .multilineTextAlignment(alignment)
        .fixedSize(horizontal: false, vertical: true)
    }
    .tollType(.detail, TollColor.label2)
    .padding(.horizontal, 4)
    .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
  }
}

/// A section's header: an eyebrow and, at the right, an optional action with its glyph ("See all ›",
/// "+ New"): a glyph-less amber word never means "act" (#72, rule 3).
public struct SectionHeader: View {
  public struct Action {
    let title: String
    let symbol: TollSymbol
    let run: () -> Void

    public init(_ title: String, symbol: TollSymbol, run: @escaping () -> Void) {
      self.title = title
      self.symbol = symbol
      self.run = run
    }
  }

  let title: String
  let action: Action?

  public init(_ title: String, action: Action? = nil) {
    self.title = title
    self.action = action
  }

  public var body: some View {
    HStack(alignment: .firstTextBaseline) {
      Text(title)
        .tollType(.eyebrow, TollColor.label2)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: 12)
      if let action {
        Button(action: action.run) {
          HStack(spacing: 4) {
            if action.symbol != .forward { glyph(action.symbol) }
            Text(action.title)
            if action.symbol == .forward { glyph(action.symbol) }
          }
        }
        .tollType(.action, TollColor.accent)
        .frame(minHeight: TollSpacing.minTapTarget)
        .padding(.vertical, -14)
      }
    }
  }

  private func glyph(_ symbol: TollSymbol) -> some View {
    Image(symbol: symbol).unredacted()
      .tollGlyph(12, weight: .bold)
      .accessibilityHidden(true)
  }
}
