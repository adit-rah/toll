import SwiftUI
import TollCore
import TollUI

/// The state, centred (#72, rule 2): its glyph before an eyebrow that says what the big time means
/// ("Apps lock at", "Apps locked until", D75), the big time, one line, the week's pauses as dots
/// while locked, and "Pause" or "Lock again" as buttons. With no time to show, the glyph stands
/// alone and large over the eyebrow (#74), at 64 pt when nothing will block.
struct HomeHero: View {
  let hero: HomeSnapshot.Hero
  let eyebrow: String
  /// "15 min before bed", under the lock's time (D76).
  var beforeBed: String?
  /// This week's start isn't the person's own (#171): its reason takes that line, so the time
  /// keeps its place (D105).
  var held: HeldStart?
  var place: HomeSnapshot.HeroPlace?
  var supply: HomeSnapshot.Supply?
  let openDoor: (() -> Void)?
  /// While a pause is open: lock now, as the pause sheet's button does.
  var lockAgain: (() -> Void)?
  /// With no night: its editor ("Set your night").
  var setNight: (() -> Void)?
  /// In the gap before bed: the helpers' sheet (D80); after bed, the same for someone lying awake.
  var openHelpers: (() -> Void)?
  /// After bed until wake (D138): the quiet button asks "Lying awake?" in the same place.
  var inBed = false
  /// In the night's hours with Dawn on: its start sheet (D123).
  var openDawn: (() -> Void)?
  /// Turned off from Settings (D141): on again at once.
  var turnOn: (() -> Void)?
  /// Screen Time off for Dusk: iOS's prompt, or iOS Settings once it was refused (#284).
  var turnOnScreenTime: (() -> Void)?
  /// Off with nothing paid for (D163): the choice, with both prices under the button when they
  /// may show (`sells`, D133); Manage subscription when Apple couldn't renew Monthly; Check again
  /// when Dusk couldn't check it.
  var turnBackOn: (() -> Void)?
  var manageSubscription: (() -> Void)?
  var checkAgain: (() -> Void)?
  var prices = StorePrices()
  var sells = true
  /// Turned off, once the free nights' skips are used up (D146): a quiet line under the state.
  var offNote: String?
  /// The state's words, or the row under them. Tonight places the words by themselves and hangs the
  /// row below, so a quiet button coming or going never moves the big time (D137).
  var part = Part.state
  @Environment(\.dynamicTypeSize) private var typeSize

  enum Part {
    case state, row
  }

  var body: some View {
    switch part {
    case .state: words.keepsSkyClear().frame(maxWidth: .infinity)
    case .row: row.keepsSkyClear().frame(maxWidth: .infinity)
    }
  }

  private var words: some View {
    VStack(spacing: 6) {
      if time != nil {
        // With a time, the time is the shape a glance meets: the state's glyph stays small,
        // before the eyebrow, and the time keeps its place (founder, #74; D86, D87).
        StateLine(eyebrow, symbol: state.symbol, tone: state.tone)
      } else {
        // With no time, the glyph stands alone and large (#74). Nothing will block: it stands in
        // for the time at 64 pt and says so to VoiceOver.
        StateMark(
          state.symbol, tone: state.tone, large: offSymbol != nil,
          spoken: offSymbol == nil ? nil : Copy.Home.notBlocking)
        Text(eyebrow).tollType(.eyebrow, TollColor.label2)
      }
      if let time {
        HeroTime(time)
        if let held {
          // Quieter than the time and its usual line: a reason, not a state (D105).
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(symbol: .timing).unredacted()
              .tollGlyph(13, weight: .medium)
              .foregroundStyle(TollColor.label2)
              .accessibilityHidden(true)
            Text(held.text).tollType(.heroLine, TollColor.label2)
              .fixedSize(horizontal: false, vertical: true)
              .accessibilityLabel(held.spoken)
          }
        } else if let beforeBed {
          // The moon says before what, without the words (D76).
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(symbol: .sleep).unredacted()
              .tollGlyph(13, weight: .medium)
              .foregroundStyle(TollColor.accent)
              .accessibilityHidden(true)
            // Wraps rather than cuts when the room is short (D139).
            Text(beforeBed).tollType(.heroLine, TollColor.label)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      } else if offSymbol == nil {
        Text(Copy.Home.noBlocks)
          .tollType(TollType(size: 40, lineHeight: 46, weight: .semibold, style: .largeTitle))
          .foregroundStyle(TollColor.label)
      }
      if !detail.isEmpty {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          if let placeSymbol {
            Image(symbol: placeSymbol).unredacted()
              .tollGlyph(13, weight: .medium)
              .foregroundStyle(TollColor.label2)
              .accessibilityHidden(true)
          }
          Text(detail).tollType(.heroLine, TollColor.label2)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      // Quieter than the state's line: a fact about the free nights, not an alarm (D146).
      if let offNote {
        Text(offNote).tollType(.detail, TollColor.label2)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.top, 4)
      }
    }
    .multilineTextAlignment(.center)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
  }

  /// Under the words, 6 pt below them as one stack had it: the pauses, then the quiet buttons.
  private var row: some View {
    VStack(spacing: 6) {
      // A night that allows none shows no dots and no Pause (D136).
      if showsPauses, let supply, supply.max > 0 {
        pauses(supply)
      }
      // Under the pauses, the same quiet shape: findable, not inviting (D61, D80). Never above the
      // time, and in bed the same place and glyph, so nothing moves at bed (D138).
      if let openHelpers {
        quietButton(
          inBed ? Copy.Helpers.inBedCapsule : Copy.Helpers.capsule, symbol: .beforeBed,
          action: openHelpers
        )
        .accessibilityHint(inBed ? Copy.Helpers.inBedCapsuleHint : Copy.Helpers.capsuleHint)
      }
      // The same quiet shape again, last: Dawn is something to start, not the state (D123).
      if let openDawn {
        quietButton(Copy.Dawn.start, symbol: .dawn, action: openDawn)
          .accessibilityHint(Copy.Dawn.startHint)
      }
      if case .noBlocks = hero, let setNight {
        PrimaryButton(Copy.Home.setNight, action: setNight).padding(.top, 18)
      }
      // The one way forward while off, a plain second-tone button: calm, not an alarm (D141).
      if hero.offersTurnOn, let turnOn {
        PrimaryButton(Copy.TurnOff.turnOn, tone: .neutral, action: turnOn)
          .accessibilityLabel(Copy.TurnOff.turnOnSpoken)
          .accessibilityHint(Copy.TurnOff.turnOnHint)
          .padding(.top, 18)
      }
      // Every state where nothing locks ends the same way: the one way back, in the same grey
      // button under its line (#284).
      if case .screenTimeOff = hero, let turnOnScreenTime {
        PrimaryButton(tone: .neutral, action: turnOnScreenTime) {
          HStack(spacing: 6) {
            Text(Copy.Home.turnOn)
            // It may leave for iOS Settings, as every way there says (design §2.6).
            Image(symbol: .openSettings).unredacted()
              .tollGlyph(13, weight: .semibold)
              .accessibilityHidden(true)
          }
        }
        .accessibilityLabel(Copy.Home.turnOnScreenTime)
        .padding(.top, 18)
      }
      if case .off(let lapse) = hero, let action = offAction {
        OffButton(lapse: lapse, action: action, prices: prices, sells: sells).padding(.top, 18)
      }
    }
    .padding(.top, hasRow ? 6 : 0)
  }

  private var offAction: (() -> Void)? {
    guard case .off(let lapse) = hero else { return nil }
    switch lapse {
    case .freeNights, .monthly: return turnBackOn
    case .billing: return manageSubscription
    case .unchecked: return checkAgain
    }
  }

  private var hasRow: Bool {
    let setsNight = if case .noBlocks = hero { setNight != nil } else { false }
    let screenTime = if case .screenTimeOff = hero { turnOnScreenTime != nil } else { false }
    let backOn = offAction != nil
    return (showsPauses && supply != nil) || openHelpers != nil || openDawn != nil || setsNight
      || (hero.offersTurnOn && turnOn != nil) || screenTime || backOn
  }

  /// The pause is the escape hatch: findable, not inviting (D61, D67). The week's pauses as dots with
  /// their count and week beside them, and a small grey quiet button, not an amber button across the
  /// screen: "Pause" while locked, "Lock again" while a pause is open.
  private func pauses(_ supply: HomeSnapshot.Supply) -> some View {
    // Side by side; stacked at larger sizes so the quiet button never squeezes.
    let layout =
      typeSize > .large
      ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
    return layout {
      HStack(spacing: 8) {
        Pips(
          filled: supply.left, total: supply.max,
          spoken: Copy.Door.pausesLeft(supply.left, of: supply.max))
        // The dots already say it to VoiceOver.
        Text(Copy.Door.pausesOf(supply.left, supply.max))
          .tollType(.detail, TollColor.label2)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityHidden(true)
      }
      if case .blocked = hero, let openDoor {
        quietButton(Copy.Home.pause, symbol: .unlock, action: openDoor)
          .accessibilityLabel(Copy.Home.pauseSpoken)
      }
      if case .paused = hero, let lockAgain {
        quietButton(Copy.Home.lockAgain, symbol: .blocked, action: lockAgain)
      }
    }
    .padding(.top, 2)
  }

  private func quietButton(_ title: String, symbol: TollSymbol, action: @escaping () -> Void)
    -> some View
  {
    Button(action: action) {
      HStack(spacing: 6) {
        Image(symbol: symbol).unredacted()
          .tollGlyph(13, weight: .semibold)
          .accessibilityHidden(true)
        Text(title)
      }
      .tollType(.smallQuiet, TollColor.label2)
      .padding(.horizontal, 12)
      .frame(minHeight: 32)
      .background(
        TollColor.surfaceRaised,
        in: RoundedRectangle(cornerRadius: TollRadius.tag, style: .continuous)
      )
      .frame(minHeight: TollSpacing.minTapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.tollPressable)
  }

  private var showsPauses: Bool {
    switch hero {
    case .blocked, .paused: true
    default: false
    }
  }

  private var state: (symbol: TollSymbol, tone: StateLine.Tone) {
    switch hero {
    case .tonight: (.later, .neutral)
    case .blocked: (.blocked, .accent)
    case .paused: (.unlock, .neutral)
    case .away: (.away, .neutral)
    case .off, .turnedOff: (.off, .neutral)
    case .screenTimeOff: (.broken, .warn)
    case .noBlocks: (.sleep, .neutral)
    }
  }

  private var offSymbol: TollSymbol? {
    switch hero {
    case .off, .turnedOff: .off
    case .screenTimeOff: .broken
    default: nil
    }
  }

  /// Where the night runs, before the line: home or anywhere before it starts; while locked, only
  /// home, since the line then says "You're home". Away and paused keep their lines bare, so the
  /// words stay where they were (D105).
  private var placeSymbol: TollSymbol? {
    switch hero {
    case .tonight: place.map { $0 == .home ? .home : .anywhere }
    case .blocked: place == .home ? .home : nil
    default: nil
    }
  }

  private var time: Date? {
    switch hero {
    case .tonight(let start, _): start
    case .blocked(let until, _): until
    case .paused(let until, _): until
    case .away(let end): end
    case .off, .turnedOff, .screenTimeOff, .noBlocks: nil
    }
  }

  private var detail: String {
    switch hero {
    case .tonight(_, let detail), .blocked(_, let detail): detail
    case .paused(_, let nightEnd): Copy.Home.thenLockedUntil(Copy.time(nightEnd))
    case .away: Copy.Home.locksWhenHome
    case .off(.freeNights(let today)): today ? Copy.Home.trialEndedToday : Copy.Home.trialEnded
    case .off(.monthly(let today)): today ? Copy.Plans.offEndedToday : Copy.Plans.offEnded
    case .off(.billing): Copy.Plans.billingOff
    case .off(.unchecked(let since)): Copy.Plans.unchecked(since: Copy.Plans.day(since))
    case .turnedOff(_, let detail): detail
    case .screenTimeOff: Copy.Home.screenTimeOffDetail
    case .noBlocks: ""
    }
  }
}
