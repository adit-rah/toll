import SwiftUI
import TollCore
import TollData
import TollUI

/// What Settings' location says, as one fact (D37).
func locationFact(_ state: LocationAccess.State) -> String {
  switch state {
  case .approximate: Copy.Setup.approximateFact
  case .denied, .notDetermined: Copy.Setup.deniedFact
  case .whileUsing, .always: Copy.Setup.whileUsingFact
  }
}
