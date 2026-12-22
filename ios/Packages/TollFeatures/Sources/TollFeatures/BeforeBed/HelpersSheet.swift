import SwiftUI
import TollCore
import TollData
import TollUI

/// Before bed (D80): three small things for the minutes between the lock and bed, a sheet over
/// Tonight from its quiet capsule or its one card. The choices, then the one picked; each ends with
/// the phone down. Nothing typed, timed or saved, and no visual pacer: the tone does the pacing,
/// or without sound a slow swell felt in the hand (D140), which the breathing page switches to.
/// Every page is the same height, so swapping pages never moves the sheet. Opened after bed (D138),
/// the choices are led by Sleep help's advice for someone lying awake (D134): get up for a while.
struct HelpersSheet: View {
  let model: AppModel
  let inBed: Bool
  let close: () -> Void
  @State private var page: Helper?
  /// The tone, observed so its page follows it; demo renders stand in a time without a sound.
  private let tone = BreathTone.shared
  /// Breathing without sound (D140), observed the same way.
  private let feel = BreathFeel.shared
  private let demoUntil: Date?
  @Environment(\.dynamicTypeSize) private var typeSize
  static let height: CGFloat = 520
  /// Room for the advice above the three, at the default size.
  static let inBedHeight: CGFloat = 610
  private var height: CGFloat { inBed ? Self.inBedHeight : Self.height }

  /// Reopened while the tone plays, it opens on the tone.
  init(
    model: AppModel, inBed: Bool = false, page: Helper? = nil, demoUntil: Date? = nil,
    close: @escaping () -> Void
  ) {
    self.model = model
    self.inBed = inBed
    self.close = close
    self.demoUntil = demoUntil
    let breathing = BreathTone.shared.playing || BreathFeel.shared.playing
    _page = State(initialValue: page ?? (breathing ? .breathe : nil))
  }

  /// The pages crossfade inside the sheet, which doesn't move, as the pause's states do (design
  /// §2.5); the tone's page swaps Stop for Done the same way when the tone ends. The stack stays
  /// while the pages come and go, so it carries the animation.
  var body: some View {
    ZStack {
      Group { content }.transition(Motion.pageSwap)
    }
    .animation(Motion.movement, value: page)
    .animation(Motion.stateChange, value: tone.playing)
    .animation(Motion.stateChange, value: feel.playing)
  }

  @ViewBuilder private var content: some View {
    switch page {
    case nil: choices
    case .list:
      HelperPage(
        helper: .list, title: Copy.Helpers.listTitle, lines: [Copy.Helpers.listBody],
        height: height
      ) {
        finish
      }
    case .breathe:
      let silent = model.breathSilent
      let until = demoUntil ?? (silent ? feel.endsAt : tone.endsAt)
      HelperPage(
        helper: .breathe, title: Copy.Helpers.breathe(minutes: model.breathMinutes),
        lines: [silent ? Copy.Helpers.breatheSilentBody : Copy.Helpers.breatheBody],
        note: until.map { until in
          silent
            ? (Copy.Helpers.feltUntil(Copy.time(until)), TollSymbol.felt)
            : (Copy.Helpers.toneUntil(Copy.time(until)), TollSymbol.tone)
        },
        height: height
      ) {
        if until != nil {
          PrimaryButton(tone: .neutral, action: { model.stopBreath() }) {
            HStack(spacing: 8) {
              Image(symbol: silent ? .stopFelt : .stopTone).unredacted()
                .accessibilityHidden(true)
              Text(silent ? Copy.Helpers.stopFelt : Copy.Helpers.stopTone)
            }
          }
          // The quiet link's place, so Stop sits where Done lands when the breath ends: the way
          // to switch between the tone and the swell, where the phone can play both (D140).
          if BreathFeel.available || demoUntil != nil {
            QuietButton(silent ? Copy.Helpers.withTone : Copy.Helpers.withoutSound) {
              model.setBreathSilent(!silent)
            }
            .frame(maxWidth: .infinity)
          } else {
            LinkRoom()
          }
        } else {
          finish
        }
      }
    case .words:
      HelperPage(
        helper: .words, title: Copy.Helpers.words,
        lines: [Copy.Helpers.wordsBody, Copy.Helpers.wordsEnd], height: height
      ) {
        finish
      }
    }
  }

  /// Each choice a row with its own glyph, so the three read apart without the words.
  private var choices: some View {
    SheetPage(height: height, overhang: 16) {
      SheetTitle(inBed ? Copy.Helpers.inBedTitle : Copy.Helpers.sheetTitle)
      if inBed {
        // The advice first, in the sentence's full colour: the helpers are the other way.
        Text(Copy.Helpers.inBedAdvice)
          .tollType(.sheetBody, TollColor.label)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.top, 10)
      }
      SheetBody(inBed ? Copy.Helpers.inBedBody : Copy.Helpers.sheetBody)
      VStack(spacing: 0) {
        choice(.list, Copy.Helpers.list, detail: Copy.Helpers.listDetail)
        Hairline()
        choice(
          .breathe, Copy.Helpers.breathe(minutes: model.breathMinutes),
          detail: model.breathSilent
            ? Copy.Helpers.breatheSilentDetail : Copy.Helpers.breatheDetail)
        Hairline()
        choice(.words, Copy.Helpers.words, detail: Copy.Helpers.wordsDetail)
      }
      .padding(.top, 20)
    } actions: {
      QuietButton(Copy.Home.notNow, action: close).frame(maxWidth: .infinity)
    }
  }

  private func choice(_ helper: Helper, _ title: String, detail: String) -> some View {
    Button {
      model.openHelper(helper)
      page = helper
    } label: {
      // Side by side with the chevron centred; at accessibility sizes the tile above the words, and
      // no chevron left alone on a line.
      let layout =
        typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: TollSpacing.rowGap))
        : AnyLayout(HStackLayout(spacing: TollSpacing.rowGap))
      layout {
        IconTile(.helper(helper), accent: false)
        RowText(title: title, detail: detail)
        if !typeSize.isAccessibilitySize {
          Spacer(minLength: 0)
          Chevron()
        }
      }
      .padding(.vertical, 8)
      .frame(minHeight: 60)
      .contentShape(Rectangle())
    }
    .buttonStyle(.tollPressable)
    .accessibilityElement(children: .combine)
  }

  /// "Done" closes the sheet; "Something else" goes back to the three.
  @ViewBuilder private var finish: some View {
    PrimaryButton(Copy.Helpers.done, action: close)
    QuietButton(Copy.Helpers.somethingElse) { page = nil }.frame(maxWidth: .infinity)
  }
}

/// One helper's page: its glyph, a title and its words, a quiet note under them (when the breath
/// ends), then its actions.
private struct HelperPage<Actions: View>: View {
  let helper: Helper
  let title: String
  let lines: [String]
  var note: (String, TollSymbol)?
  let height: CGFloat
  @ViewBuilder let actions: Actions
  @Environment(\.night) private var isNight
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    SheetPage(height: height, overhang: 16) {
      ZStack {
        if helper == .breathe && contrast != .increased {
          Circle()
            .fill(
              RadialGradient(
                colors: [
                  TollColor.accent.opacity(isNight ? 0.06 : 0.22),
                  TollColor.accent.opacity(isNight ? 0.02 : 0.06),
                  .clear,
                ],
                center: .center, startRadius: 8, endRadius: 56)
            )
            .frame(width: 112, height: 112)
            .padding(-32)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        IconTile(.helper(helper), size: .sheet, accent: helper == .breathe)
      }
      SheetTitle(title).padding(.top, 18)
      ForEach(lines, id: \.self) { SheetBody($0) }
      if let note { Footnote(note.0, symbol: note.1).padding(.top, 14) }
    } actions: {
      actions
    }
  }
}
