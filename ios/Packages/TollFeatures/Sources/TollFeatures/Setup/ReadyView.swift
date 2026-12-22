import SwiftUI
import TollCore
import TollUI

/// Ready (D68, #76, #144, D156): setup ends on the night. A tick before the eyebrow, when apps
/// lock, and tonight drawn lock · sleep · open across the sky Tonight opens with once Done is
/// tapped (`TonightSky.ready`), so the two are one place; then the free nights in one sentence
/// (D152). The picture says the lock, sleep and open times; at accessibility sizes, where its
/// labels stop growing, the three are lines under it that grow with the text. Where it runs, the
/// apps and the pauses are on Tonight and Blocks, and what the first nights are like in How it
/// works (D152). It scrolls at accessibility sizes, where the free nights scroll with it and only
/// Done stays pinned (#168). No back button: onboarding is done.
struct ReadyView: View {
  let model: SetupModel
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let now = model.app.now
    let scrolls = typeSize.isAccessibilitySize
    let draft = model.draft
    SkySetupPage(sky: sky(now), scrolls: scrolls, lowPower: model.app.lowPower) {
      VStack(alignment: .leading, spacing: 0) {
        header(now)
        if let night = NightPicture(
          draft.schedule, gap: draft.before.start, after: draft.after.start, now: now,
          calendar: .current)
        {
          NightPictureView(picture: night)
            .padding(.vertical, 16)
            .padding(.horizontal, TollSpacing.cardPadding)
            .tollSurface(elevation: .elevated)
            .accessibilityHidden(scrolls)
            .keepsSkyClear()
            .padding(.top, 28)
          if scrolls {
            ReadyFacts(night: night).padding(.top, 24)
          }
        }
        if scrolls {
          trial(now).padding(.top, 32)
        }
      }
      .padding(.top, TollSpacing.barHeight)
      .padding(.bottom, 24)
    } bar: {
      if !scrolls {
        trial(now).padding(.bottom, TollSpacing.aboveButton)
      }
      PrimaryButton(Copy.Setup.done) { model.finish() }
    }
    .navigationBarBackButtonHidden()
  }

  /// The sky Tonight will open with: this night, the free nights' start, the nights already lit.
  private func sky(_ now: Date) -> TonightSky {
    let app = model.app
    return .ready(
      state: app.state, sleep: model.sleepBlock, trialStart: model.startDate ?? now, log: app.log,
      history: app.history, now: now, calendar: .current, config: app.config)
  }

  /// "You're set" under its tick, as on Tonight (#72, #76), and when apps lock, where every setup
  /// title sits.
  private func header(_ now: Date) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 4) {
        StateMark(.done, tone: .accent).padding(.leading, -8)
        Text(Copy.Setup.readyEyebrow).tollType(.eyebrow, TollColor.label2)
      }
      .keepsSkyClear()
      .padding(.top, TollSpacing.setupTitleGap)
      Text(line(now))
        .tollType(.setupTitle, TollColor.label)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
        .keepsSkyClear()
        .padding(.top, 8)
    }
  }

  /// The free nights as segments, none used yet (#77), over the words; on a fresh start, tonight's
  /// ringed as on the pill: tonight is the first (#66).
  @ViewBuilder private func trial(_ now: Date) -> some View {
    if let footnote = footnote(now) {
      VStack(spacing: 8) {
        if model.offer(now: now).isFree {
          FreeNights(
            used: 0, total: model.app.config.trial.nights, tonight: freshStart(now) ? 0 : nil,
            spoken: footnote
          )
          .accessibilityHidden(true)
        }
        Footnote(footnote, alignment: .center)
          .padding(.horizontal, 12)
      }
      .frame(maxWidth: .infinity)
      .keepsSkyClear()
    }
  }

  private func freshStart(_ now: Date) -> Bool {
    if case .fresh = model.offer(now: now) { return true }
    return false
  }

  /// From the stored trial start, so a reinstall or a new phone isn't promised more (#46, D78).
  private func footnote(_ now: Date) -> String? {
    let day = { (date: Date) in date.formatted(.dateTime.month(.abbreviated).day()) }
    switch model.offer(now: now) {
    case .fresh(let end?), .running(let end):
      return Copy.Setup.freeUntil(day(end), model.app.prices)
    case .used: return Copy.Setup.freeNightsEnded
    case .fresh(nil), .purchased: return nil
    }
  }

  private func line(_ now: Date) -> String {
    let lock = model.lockSchedule
    if let night = lock.occurrence(containing: now, calendar: .current) {
      return Copy.Setup.readyNow(Copy.time(night.end))
    }
    let start = lock.nextStart(after: now, calendar: .current) ?? now
    return Copy.Setup.readyLine(Copy.time(start))
  }
}

/// The night's lock, sleep and open as lines at accessibility sizes, each led by the glyph the
/// picture uses (design §2.6), in type that grows: the picture's own labels stop at a chart's size.
/// Lines on the sky, not a card of rows (D156). VoiceOver reads these and not the picture then.
private struct ReadyFacts: View {
  let night: NightPicture

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      fact(.blocked, Copy.Fit.lockAt(night.lockTime ?? night.start))
      fact(.sleep, Copy.Gap.sleepSpan(night.start, night.end))
      fact(.open, Copy.Fit.openAt(night.openTime ?? night.end))
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func fact(_ symbol: TollSymbol, _ text: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Image(symbol: symbol).unredacted()
        .tollGlyph(15, weight: .semibold, relativeTo: .callout)
        .foregroundStyle(TollColor.accent)
        .accessibilityHidden(true)
      Text(text)
        .tollType(.rowTitle, TollColor.label)
        .monospacedDigit()
        .fixedSize(horizontal: false, vertical: true)
    }
    .keepsSkyClear()
  }
}
