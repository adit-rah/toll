import SwiftUI
import TollCore
import TollData
import TollUI

/// "Turn Dusk back on · $9.99 once, for good": the one card after the trial (D33), with Off's glyph,
/// and the one thing to tap there (the audit). The price is StoreKit's, nil until it answers. In the
/// night's hours the card stays without its price (`sells`, D133).
struct OffCard: View {
  let price: String?
  var sells = true
  let open: () -> Void

  var body: some View {
    Button(action: open) {
      Card {
        CardRow(
          Copy.Home.turnBackOn, detail: sells ? Copy.Home.onceEveryNight(price) : nil,
          size: RowSize(minHeight: 68, tile: .large)
        ) {
          IconTile(.off, size: .large)
        } trailing: {
          Chevron()
        }
      }
    }
    .buttonStyle(.plain)
  }
}

/// What Settings' location says, as one fact (D37).
func locationFact(_ state: LocationAccess.State) -> String {
  switch state {
  case .approximate: Copy.Setup.approximateFact
  case .denied, .notDetermined: Copy.Setup.deniedFact
  case .whileUsing, .always: Copy.Setup.whileUsingFact
  }
}
