import SwiftUI
import TollCore
import TollUI

/// Tonight's band, laid out from `TonightBand`: at most one card, and last night's row under it,
/// nearest the strip. While last night is open, the card above fades out in place (design §2.5),
/// so nothing is pushed into the state; folding brings it back the same way.
struct TonightBandView: View {
  let home: HomeSnapshot
  var locationFact = Copy.Setup.whileUsingFact
  @Binding var lastNightOpen: Bool
  /// Below accessibility sizes the band keeps its bottom edge above the strip and last night opens
  /// upward; at accessibility sizes it sits in the column and opens downward.
  var growsUp = true
  var actions = TonightBandActions()

  /// Two items sit as far apart as the card under the pill at accessibility sizes (D48).
  private static let between: CGFloat = 12

  private var night: Morning? { home.band.hasLastNight ? home.lastNight : nil }

  var body: some View {
    Group {
      if growsUp {
        floating
      } else {
        VStack(spacing: Self.between) {
          if !(lastNightOpen && night != nil) { card(hidden: false) }
          lastNight
        }
      }
    }
    .accessibilityElement(children: .contain)
  }

  /// The card sits over a hidden copy of the folded row and the row lies over both, so the card
  /// keeps its place while hidden and the open card grows over its room. Offered less room than it
  /// would like (#162), only the open card gives way: it scrolls inside.
  private var floating: some View {
    ZStack(alignment: .bottom) {
      if let night, home.band.card?.waitsForRoom == true {
        // An offer that doesn't fit above the strip with the folded row waits for the row to go
        // (D161): the layout offers only the room there, and this takes the first that fits.
        // Measured folded, so opening the row never sends the card away; it fades as before.
        ViewThatFits(in: .vertical) {
          room
          folded(night)
        }
      } else {
        room
      }
      lastNight
    }
  }

  private var room: some View {
    VStack(spacing: Self.between) {
      card(hidden: lastNightOpen && night != nil)
      if let night { folded(night) }
    }
    .fixedSize(horizontal: false, vertical: true)
  }

  private func folded(_ night: Morning) -> some View {
    LastNightBand(night: night, open: .constant(false), live: false, putAway: {}).hidden()
  }

  @ViewBuilder private func card(hidden: Bool) -> some View {
    if let card = home.band.card {
      item(card)
        .animation(Motion.stateChange) { $0.opacity(hidden ? 0 : 1) }
        .allowsHitTesting(!hidden)
        .accessibilityHidden(hidden)
        .transition(.opacity.animation(Motion.stateChange))
        .id(card)
        .modifier(FadesOnItsOwn(item: card, spoken: spoken(card), faded: actions.faded))
    }
  }

  /// What VoiceOver says as a fading item arrives: its words, as the card shows them.
  private func spoken(_ item: TonightBand.Item) -> String {
    switch item {
    case .headsUpOn:
      [
        Copy.HeadsUp.isOn,
        Copy.HeadsUp.cardDetail(
          time: home.headsUp.map { Copy.time($0.at) },
          minutes: TollConfig.defaults.headsUp.leadMinutes),
      ].joined(separator: ". ")
    case .dawnOn: [Copy.Dawn.isOn, Copy.Dawn.isOnDetail].joined(separator: ". ")
    case .notNowNote: Copy.Home.findInSettings
    default: ""
    }
  }

  @ViewBuilder private var lastNight: some View {
    if let night {
      LastNightBand(
        night: night, open: $lastNightOpen, scrollsInside: growsUp, openSky: actions.openSky
      ) {
        lastNightOpen = false
        actions.putAwayLastNight(night.night)
      }
    }
  }

  @ViewBuilder private func item(_ item: TonightBand.Item) -> some View {
    switch item {
    case .screenTimeOff:
      NoteCard(Copy.Home.screenTimeOffCard, severity: .broken) {
        SettingsLink(Copy.Home.turnOn, action: actions.turnOnScreenTime)
      }
    case .readOnly:
      // Each note its own glyph, so neither reads as the location note (#70, one concept per
      // symbol): changes that can't be saved, and a night that came back without its apps.
      NoteCard(Copy.Home.readOnlyCard, symbol: .readOnly, severity: .degraded)
    case .recovered:
      NoteCard(Copy.Home.recoveredCard, symbol: .apps, severity: .degraded) {
        SettingsLink(Copy.Home.chooseApps, action: actions.chooseNightApps)
      }
    // Last night's moon: the note is about the night, and it's already set up again (D130).
    case .missedNight:
      NoteCard(Copy.Home.missedNightCard, symbol: .sleep, severity: .degraded)
    // Apps that can't be read back on this phone (D133): the same glyph and way forward as above.
    case .appsLost:
      NoteCard(Copy.Home.appsLostCard, symbol: .apps, severity: .degraded) {
        SettingsLink(Copy.Home.chooseApps, action: actions.chooseNightApps)
      }
    // Apple couldn't renew Monthly and keeps it on (D163): Apple's own sheet, inside Dusk, so a
    // plain link without the glyph for leaving.
    case .billing:
      NoteCard(
        Copy.Plans.billingCard(until: Copy.Plans.day(home.billingUntil ?? Date())),
        symbol: .billing, severity: .degraded
      ) {
        Button(Copy.Plans.manage, action: actions.manageSubscription)
          .buttonStyle(QuietButtonStyle(tone: .accent, type: .link))
          .frame(minHeight: TollSpacing.minTapTarget)
      }
    // While Using before iOS has asked for Always (D153): the one prompt, from here, in Dusk;
    // after it, only iOS Settings can change it.
    case .location:
      NoteCard(locationFact, severity: .degraded) {
        if actions.asksAlways {
          Button(Copy.Home.chooseAlways, action: actions.fixLocation)
            .buttonStyle(QuietButtonStyle(tone: .accent, type: .link))
            .frame(minHeight: TollSpacing.minTapTarget)
        } else {
          SettingsLink(Copy.Home.fixInSettings, action: actions.fixLocation)
        }
      }
    case .card(let card):
      TonightCardView(
        card: card, headsUp: home.headsUp, gap: home.gapCard, untilBed: home.untilBed,
        dawnEnd: home.dawnEnd,
        open: { actions.openCard(card) }, dismiss: { actions.dismissCard(card) })
    // The offer's answer (#160): the bell on, with its time; or refused, the way to iOS Settings.
    // A confirmation has no button: it fades on its own (D137).
    case .headsUpOn:
      BandCard(
        symbol: .headsUp, title: Copy.HeadsUp.isOn,
        detail: Copy.HeadsUp.cardDetail(
          time: home.headsUp.map { Copy.time($0.at) },
          minutes: TollConfig.defaults.headsUp.leadMinutes),
        action: nil, dismiss: nil, done: true, open: {}, putAway: {})
    case .headsUpDenied:
      BandCard(
        symbol: .headsUp, title: Copy.HeadsUp.refused, detail: Copy.HeadsUp.refusedDetail,
        action: Copy.HeadsUp.openSettings, dismiss: Copy.HeadsUp.turnOff, leaves: true,
        open: actions.openNotificationSettings, putAway: actions.headsUpSeen)
    // Dawn's answer (D123): on, and where to start it.
    case .dawnOn:
      BandCard(
        symbol: .dawn, title: Copy.Dawn.isOn, detail: Copy.Dawn.isOnDetail, action: nil,
        dismiss: nil, done: true, open: {}, putAway: {})
    // After "Not now", which is final (D137): where the offer lives now, quieter than a card.
    case .notNowNote:
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Image(symbol: .settings).unredacted()
          .tollGlyph(13, weight: .medium)
          .accessibilityHidden(true)
        Text(Copy.Home.findInSettings)
          .fixedSize(horizontal: false, vertical: true)
      }
      .tollType(.detail, TollColor.label2)
      .padding(.horizontal, TollSpacing.cardPadding)
      .frame(maxWidth: .infinity, minHeight: TollSpacing.minTapTarget, alignment: .leading)
      .accessibilityElement(children: .combine)
    case .flow(let id):
      // Each one-time flow in its own words, on the offers' quiet card: #1 Fit Dusk to your sleep
      // (#144), #2 personal timing (#171).
      Group {
        if id == Flows.timing.id {
          BandCard(
            symbol: .timing, title: Copy.Timing.cardTitle,
            detail: Copy.Timing.cardDetail(TollConfig.defaults.timing.mostMinutes),
            action: Copy.Timing.cardAction, dismiss: Copy.Home.notNow, open: actions.openFlow,
            putAway: actions.notNowFlow)
        } else {
          BandCard(
            symbol: .sleep, title: Copy.Fit.cardTitle, detail: Copy.Fit.cardDetail,
            action: Copy.Fit.cardAction, dismiss: Copy.Home.notNow, open: actions.openFlow,
            putAway: actions.notNowFlow)
        }
      }
      .onAppear(perform: actions.flowShown)
    case .lastNight:
      EmptyView()
    }
  }
}

/// What the band's items do; Tonight passes its own.
struct TonightBandActions {
  /// The location note's action: iOS's Always prompt while `asksAlways`, else iOS Settings.
  var fixLocation: () -> Void = {}
  var asksAlways = false
  var turnOnScreenTime: () -> Void = {}
  var chooseNightApps: () -> Void = {}
  var openCard: (TonightCard) -> Void = { _ in }
  var dismissCard: (TonightCard) -> Void = { _ in }
  var putAwayLastNight: (Date) -> Void = { _ in }
  /// Last night's star: Your sleep, opened at the sky (D155).
  var openSky: () -> Void = {}
  var openFlow: () -> Void = {}
  var notNowFlow: () -> Void = {}
  var flowShown: () -> Void = {}
  /// The heads-up refused by iOS (#160, D133): "Turn off" puts it away; iOS Settings allows it.
  var headsUpSeen: () -> Void = {}
  var openNotificationSettings: () -> Void = {}
  /// Apple's sheet for Monthly, from the billing note (D163).
  var manageSubscription: () -> Void = {}
  /// A confirmation or the note after "Not now" has faded, or Tonight was left while VoiceOver
  /// kept it (D137): it's done.
  var faded: (TonightBand.Item) -> Void = { _ in }
}

/// A confirmation, or the note after "Not now" (`TonightBand.Item.fades`, D137): it fades in with
/// the band's 200 ms, is said to VoiceOver as it arrives, and after `band.fadeSeconds` fades out
/// the same way. While VoiceOver runs it stays until the person leaves Tonight, since a timed
/// card can go before it's been heard.
struct FadesOnItsOwn: ViewModifier {
  let item: TonightBand.Item
  let spoken: String
  let faded: (TonightBand.Item) -> Void
  @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

  func body(content: Content) -> some View {
    if item.fades {
      content
        .onAppear { AccessibilityNotification.Announcement(spoken).post() }
        .task(id: voiceOver) {
          guard !voiceOver else { return }
          try? await Task.sleep(for: .seconds(TollConfig.defaults.band.fadeSeconds))
          if !Task.isCancelled { faded(item) }
        }
    } else {
      content
    }
  }
}
