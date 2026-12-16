import SwiftUI
import TollCore
import TollUI

/// The free nights' counts on the purchase sheet: never "5 of 7", and no zeros, since a shortfall
/// isn't shown (D65), least of all when asking for money (the audit). Frozen once they've ended
/// (#48); nothing once anything is paid for.
struct PurchaseStats: View {
  let free: TollCore.FreeNights?

  var body: some View {
    let nights = free?.nightsBlocked ?? 0
    let choseSleep = free?.timesStopped ?? 0
    if nights > 0 || choseSleep > 0 {
      AdaptiveStack(spacing: 12) {
        if nights > 0 {
          Stat(value: "\(nights)", label: Copy.Home.nightsLabel(nights), symbol: .sleep)
        }
        if choseSleep > 0 {
          Stat(
            value: "\(choseSleep)", label: Copy.Home.putDownLabel(choseSleep), symbol: .phoneDown)
        }
      }
      .padding(.vertical, TollSpacing.statsCardVertical)
      .padding(.horizontal, TollSpacing.cardPadding)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        TollColor.surfaceRaised,
        in: RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous)
      )
      .padding(.top, 22)
    }
  }
}

/// What either keeps and what happens without (D163): no account, nothing leaves the phone, nothing
/// locks without one, and nothing set up is lost.
struct PurchaseFootnote: View {
  var body: some View {
    Text(Copy.Purchase.footnote)
      .tollType(TollType(size: 12, lineHeight: 17, weight: .regular, style: .caption))
      .foregroundStyle(TollColor.label2)
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity)
  }
}

/// The subscription's terms (App Store guideline 3.1.2, D163): its price and length, that it
/// renews until cancelled and how to cancel, then the Terms of Use and the Privacy Policy, which
/// leave the app and say so.
struct PurchaseTerms: View {
  let prices: StorePrices

  var body: some View {
    VStack(spacing: 6) {
      footnote(Copy.Purchase.terms(prices))
      HStack(spacing: 20) {
        if let terms = AppLinks.terms { link(Copy.Purchase.termsOfUse, terms) }
        if let privacy = AppLinks.privacy { link(Copy.Purchase.privacyPolicy, privacy) }
      }
      .frame(maxWidth: .infinity)
    }
  }

  private func footnote(_ text: String) -> some View {
    Text(text)
      .tollType(TollType(size: 12, lineHeight: 17, weight: .regular, style: .caption))
      .foregroundStyle(TollColor.label2)
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity)
  }

  private func link(_ title: String, _ url: URL) -> some View {
    Link(destination: url) {
      HStack(spacing: 4) {
        Text(title)
        Image(symbol: .openSettings).unredacted()
          .tollGlyph(11, weight: .semibold)
          .accessibilityHidden(true)
      }
      .tollType(.smallQuiet, TollColor.accent)
      .frame(minHeight: TollSpacing.minTapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.tollPressable)
  }
}

/// Before buying Legacy Edition with Monthly on, on the purchase sheet and setup's deal: it
/// doesn't cancel Monthly, so nobody pays twice without knowing (D163).
struct MonthlyStaysOnNote: View {
  let manage: () -> Void

  var body: some View {
    NoteCard(Copy.Purchase.monthlyStaysOn, symbol: .subscription) {
      Button(Copy.Plans.manage, action: manage)
        .buttonStyle(QuietButtonStyle(tone: .accent, type: .link))
        .frame(minHeight: TollSpacing.minTapTarget)
    }
  }
}
