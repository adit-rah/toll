import SwiftUI
import TollCore
import TollUI

/// An eyebrow 4 pt in, 8 pt over its card; 14 pt between one card and the next eyebrow.
struct SettingsSection<Content: View>: View {
  let title: String
  var top: CGFloat = 14
  @ViewBuilder let content: Content

  init(_ title: String, top: CGFloat = 14, @ViewBuilder content: () -> Content) {
    self.title = title
    self.top = top
    self.content = content()
  }

  var body: some View {
    Text(title)
      .tollType(.eyebrow, TollColor.label2)
      .padding(.horizontal, 4)
      .padding(.top, top)
      .accessibilityAddTraits(.isHeader)
    content.padding(.top, 8)
  }
}

/// A plain row: 46 pt for one line, 54 pt with a detail, and whatever sits at its end.
struct SettingsRow<Trailing: View>: View {
  let title: String
  let detail: String?
  let minHeight: CGFloat?
  /// A small trailing glyph (a chevron, the leaves-the-app arrow) stays beside the title at
  /// accessibility sizes instead of sitting alone on a line of its own (the audit).
  let glyph: Bool
  /// What the row is about, as a tile before it (#79): the wordless test reads a list of rows by
  /// their tiles, so "Is everything working?" names each thing it checks.
  let symbol: TollSymbol?
  let trailing: Trailing

  init(
    _ title: String, detail: String? = nil, minHeight: CGFloat? = nil, glyph: Bool = false,
    symbol: TollSymbol? = nil, @ViewBuilder trailing: () -> Trailing
  ) {
    self.title = title
    self.detail = detail
    self.minHeight = minHeight
    self.glyph = glyph
    self.symbol = symbol
    self.trailing = trailing()
  }

  var body: some View {
    HStack(spacing: TollSpacing.rowGap) {
      if let symbol { IconTile(symbol, accent: false) }
      if glyph {
        HStack(spacing: TollSpacing.rowGap) {
          RowText(title: title, detail: detail)
          trailing
        }
      } else {
        AdaptiveStack(spacing: TollSpacing.rowGap) {
          RowText(title: title, detail: detail)
          trailing
        }
      }
    }
    .padding(.vertical, 8)
    .frame(minHeight: minHeight ?? (symbol != nil ? 60 : detail == nil ? 46 : 54))
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }
}

extension SettingsRow where Trailing == EmptyView {
  init(
    _ title: String, detail: String? = nil, minHeight: CGFloat? = nil, symbol: TollSymbol? = nil
  ) {
    self.init(title, detail: detail, minHeight: minHeight, symbol: symbol) { EmptyView() }
  }
}

/// Free nights in Settings' App card (#168): its tile, the title, the nights as segments (a week to
/// a row, tonight's ringed, as on Tonight's pill) and which night it is, then the purchase.
struct FreeNightsRow<Trailing: View>: View {
  let detail: String?
  let used: Int
  let total: Int
  let tonight: Int?
  @ViewBuilder let trailing: Trailing

  var body: some View {
    HStack(spacing: TollSpacing.rowGap) {
      IconTile(.freeNights, accent: false)
      AdaptiveStack(spacing: TollSpacing.rowGap) {
        VStack(alignment: .leading, spacing: 6) {
          RowText(title: Copy.Settings.freeNights, detail: detail)
          FreeNights(used: used, total: total, tonight: tonight, spoken: detail ?? "")
            .accessibilityHidden(true)
        }
        trailing
      }
    }
    .padding(.vertical, 10)
    .frame(minHeight: 60)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }
}

/// Appearance with its tile (#168): the picker beside the title while both fit on one line, else
/// under it, so the title never breaks mid-word.
struct AppearanceRow: View {
  @Binding var selection: Appearance

  var body: some View {
    HStack(spacing: TollSpacing.rowGap) {
      IconTile(.appearance, accent: false)
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 8) {
          title.fixedSize()
          Spacer(minLength: 0)
          AppearancePicker(selection: $selection)
        }
        // The picker's touch area reaches 6 pt past its track, so the track still sits 8 under.
        VStack(alignment: .leading, spacing: 2) {
          title
          AppearancePicker(selection: $selection)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .padding(.vertical, 8)
    .frame(minHeight: 60)
  }

  /// The default is said under the title (D140); the picker is too tight to mark it.
  private var title: some View {
    RowText(title: Copy.Settings.appearance, detail: Copy.Settings.appearanceDefault)
  }
}

/// Dark · Light · Match iPhone as the board draws it: 13 pt segments in a 32 pt track, the chosen
/// one raised. Apple's segmented control is too wide to sit beside the row's title. Each segment
/// answers a touch 44 pt tall, past the track's edges (design §4, D139).
struct AppearancePicker: View {
  @Binding var selection: Appearance

  var body: some View {
    HStack(spacing: 0) {
      ForEach(Appearance.allCases) { option in
        let chosen = option == selection
        Button {
          selection = option
        } label: {
          Text(option.title)
            .tollType(
              TollType(
                size: 13, lineHeight: 18, weight: chosen ? .semibold : .medium, style: .footnote)
            )
            .foregroundStyle(chosen ? TollColor.label : TollColor.label2)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(minWidth: TollSpacing.minTapTarget, minHeight: 28)
            .background(
              chosen ? TollColor.surface : .clear,
              in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
            .frame(height: TollSpacing.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
      }
    }
    .padding(.horizontal, 2)
    .background {
      RoundedRectangle(cornerRadius: 9, style: .continuous)
        .fill(TollColor.surfaceRaised)
        .frame(height: 32)
    }
    .fixedSize(horizontal: true, vertical: false)
    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    .tollHaptic(.selection, trigger: selection)
  }
}

/// How it works, as a sheet, with a button to close it: a swipe isn't the only way out (the audit).
struct HowItWorks: View {
  let config: TollConfig
  /// The night's own count (D136); nil, the config's.
  var nightPauses: Int?

  var body: some View {
    // Seven paragraphs since setup's what-to-expect lines moved here (D152): tall enough that the
    // last isn't under Done.
    HelpSheet(
      Copy.Settings.howItWorks,
      lines: Copy.Settings.howItWorksLines(config, nightPauses: nightPauses), height: 730)
  }
}

/// Help's sheets: a title, its paragraphs and Done. Sleep help (D134) is three short ones.
struct HelpSheet: View {
  let title: String
  let lines: [String]
  let height: CGFloat
  @Environment(\.dismiss) private var dismiss

  init(_ title: String, lines: [String], height: CGFloat) {
    self.title = title
    self.lines = lines
    self.height = height
  }

  var body: some View {
    SheetPage(height: height) {
      SheetTitle(title)
      ForEach(lines, id: \.self) { line in
        Text(line)
          .tollType(.sheetBody, TollColor.label)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.top, 12)
      }
    } actions: {
      PrimaryButton(Copy.Setup.done) { dismiss() }
    }
  }
}

extension HelpSheet {
  static var sleepHelp: HelpSheet {
    HelpSheet(Copy.Settings.sleepHelp, lines: Copy.Settings.sleepHelpLines, height: 440)
  }
}

/// Where the policy and support live, from Info.plist so they change without a code edit.
enum AppLinks {
  static var privacy: URL? { string("TollPrivacyURL").flatMap(URL.init(string:)) }
  /// The Terms of Use beside the subscription's terms (3.1.2, D163).
  static var terms: URL? { string("TollTermsURL").flatMap(URL.init(string:)) }
  static var supportAddress: String? { string("TollSupportEmail") }
  static var support: URL? { supportAddress.flatMap { URL(string: "mailto:\($0)") } }
  static var version: String {
    "\(string("CFBundleShortVersionString") ?? "?") (\(string("CFBundleVersion") ?? "?"))"
  }

  private static func string(_ key: String) -> String? {
    (Bundle.main.object(forInfoDictionaryKey: key) as? String).flatMap { $0.isEmpty ? nil : $0 }
  }
}
