import SwiftUI
import TollCore
import TollUI

/// Ready (D68, #76, #144): tonight as pictures. A tick before the eyebrow, when apps lock, tonight
/// drawn lock · sleep · open, the same three as lines, and the free nights in one sentence (D152).
/// Where it runs, the apps and the pauses are on Tonight and Blocks, and what the first nights are
/// like in How it works (D152). It scrolls at accessibility sizes, where the free nights' footnote
/// scrolls with it and only Done stays pinned (#168). No back button: onboarding is done.
struct ReadyView: View {
  let model: SetupModel
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    SetupPage(
      title: line, eyebrow: Copy.Setup.readyEyebrow, eyebrowSymbol: .done
    ) {
      let draft = model.draft
      if let night = NightPicture(
        draft.schedule, gap: draft.before.start, after: draft.after.start, now: Date(),
        calendar: .current)
      {
        NightPictureView(picture: night).padding(.top, 20)
        // The night in three lines, in the picture's order: lock, sleep, open. How long each side
        // is was the step before's (D152).
        Card {
          CardRow(Copy.Fit.lockAt(night.lockTime ?? night.start), size: .list) {
            IconTile(.blocked, accent: false)
          }
          CardRow(Copy.Gap.sleepSpan(night.start, night.end), size: .list) {
            IconTile(.sleep)
          }
          CardRow(Copy.Fit.openAt(night.openTime ?? night.end), size: .list) {
            IconTile(.open, accent: false)
          }
        }
        .padding(.top, 16)
      }
      if typeSize.isAccessibilitySize {
        trial.padding(.top, 24)
      }
    } actions: {
      if !typeSize.isAccessibilitySize {
        trial.padding(.bottom, TollSpacing.aboveButton)
      }
      PrimaryButton(Copy.Setup.done) { model.finish() }
    }
    .navigationBarBackButtonHidden()
  }

  /// The free nights as segments, none used yet (#77), over the words; on a fresh start, tonight's
  /// ringed as on the pill: tonight is the first (#66).
  @ViewBuilder private var trial: some View {
    if let footnote {
      VStack(spacing: 8) {
        if model.offer(now: Date()).isFree {
          FreeNights(
            used: 0, total: model.app.config.trial.nights, tonight: freshStart ? 0 : nil,
            spoken: footnote
          )
          .accessibilityHidden(true)
        }
        Footnote(footnote, alignment: .center)
          .padding(.horizontal, 12)
      }
      .frame(maxWidth: .infinity)
    }
  }

  private var freshStart: Bool {
    if case .fresh = model.offer(now: Date()) { return true }
    return false
  }

  /// From the stored trial start, so a reinstall or a new phone isn't promised more (#46, D78).
  private var footnote: String? {
    let day = { (date: Date) in date.formatted(.dateTime.month(.abbreviated).day()) }
    switch model.offer(now: Date()) {
    case .fresh(let end?), .running(let end):
      return Copy.Setup.freeUntil(day(end), price: model.app.price)
    case .used: return Copy.Setup.freeNightsEnded(price: model.app.price)
    case .fresh(nil), .purchased: return nil
    }
  }

  private var line: String {
    let now = Date()
    let lock = model.lockSchedule
    if let night = lock.occurrence(containing: now, calendar: .current) {
      return Copy.Setup.readyNow(Copy.time(night.end))
    }
    let start = lock.nextStart(after: now, calendar: .current) ?? now
    return Copy.Setup.readyLine(Copy.time(start))
  }
}
