import SwiftUI
import TollCore
import TollUI

/// Off's one way on (D161), by why it's off (D163), a plain grey button as every state where
/// nothing locks has: the choice, with both prices under it by day (`Selling`), which VoiceOver
/// reads as its value; Manage subscription when Apple couldn't renew Monthly; Check again when
/// Dusk couldn't check it.
struct OffButton: View {
  let lapse: HomeSnapshot.Lapse
  let action: () -> Void
  let prices: StorePrices
  let sells: Bool

  var body: some View {
    switch lapse {
    case .freeNights, .monthly:
      VStack(spacing: 8) {
        PrimaryButton(Copy.Home.turnBackOn, tone: .neutral, action: action)
          .accessibilityValue(sells ? Copy.Plans.both(prices) : "")
        if sells {
          Text(Copy.Plans.both(prices))
            .tollType(.detail, TollColor.label2)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
        }
      }
    case .billing:
      PrimaryButton(Copy.Plans.manage, tone: .neutral, action: action)
    case .unchecked:
      PrimaryButton(Copy.Plans.checkAgain, tone: .neutral, action: action)
    }
  }
}
