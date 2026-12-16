import SwiftUI
import TollCore
import TollData
import TollUI

/// Tonight, the first tab (D63): the bar, a quiet pill, what tonight holds and the strip, at the
/// boards' gaps. The week is on Your sleep and the blocks on Blocks. Laid out from a `HomeSnapshot`; nothing
/// here decides anything.
struct HomeView: View {
  let home: HomeSnapshot
  let prices: StorePrices
  var locationFact = Copy.Setup.whileUsingFact
  let openSettings: () -> Void
  /// The pause sheet for this block (D136): the night's from the hero, a day block's from its
  /// line; nil lets the sheet pick.
  let openDoor: (BlockID?) -> Void
  /// While a pause is open, from the hero or a day block's line (the sheet can be swiped away).
  var lockAgain: () -> Void = {}
  let openPurchase: () -> Void
  /// Apple's sheet for Monthly: Off in billing retry, and the band's billing note (D163).
  var manageSubscription: () -> Void = {}
  /// Off because Dusk couldn't check Monthly: StoreKit asked again (D163).
  var checkStore: () -> Void = {}
  let fixLocation: () -> Void
  /// While Using and Always never asked (D153): the location note asks in Dusk.
  var asksAlways = false
  var turnOnScreenTime: () -> Void = {}
  /// The night came back without its apps (#140): Apple's picker over the night's editor.
  var chooseNightApps: () -> Void = {}
  /// The Tonight card's link and its "Not now" (#102).
  var openCard: (TonightCard) -> Void = { _ in }
  var dismissCard: (TonightCard) -> Void = { _ in }
  /// Before bed's helpers, from the quiet button in the gap (D80) or in bed (D138).
  var openHelpers: () -> Void = {}
  /// Dawn's start sheet, from Start dawn in the night's hours (D123).
  var openDawn: () -> Void = {}
  /// Dusk turned off from Settings: on again (D141).
  var turnOn: () -> Void = {}
  /// Last night's card's "OK": put away for this morning, by the night's key.
  var putAwayLastNight: (Date) -> Void = { _ in }
  /// Last night's star on its row, on the first morning and landmark mornings: Your sleep (D155).
  var openSky: () -> Void = {}
  /// A block's editor, from the strip's snippet (D75).
  var openBlock: (BlockID) -> Void = { _ in }
  /// The one-time flow's card in the band (D92): its action, "Not now", and that it was seen.
  var openFlow: () -> Void = {}
  var notNowFlow: () -> Void = {}
  var flowShown: () -> Void = {}
  /// The heads-up refused by iOS in the band (#160, D133): "Turn off", and iOS Settings.
  var headsUpSeen: () -> Void = {}
  var openNotificationSettings: () -> Void = {}
  /// A confirmation or the note after "Not now" is done: faded, or Tonight left (D137).
  var faded: (TonightBand.Item) -> Void = { _ in }
  /// Demo renders open the strip on this segment's snippet: a block, or "lastNight" (docs/renders.md).
  var snippet: String?
  /// Demo renders open last night's card in the band.
  var lastNightStartsOpen = false
  /// Low Power Mode: the sky's nebula holds still (D145).
  var lowPower = false
  /// Last night's card in the band, open or folded to its row. Never kept: folded each time Tonight
  /// appears.
  @State private var lastNightOpen = false
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.scenePhase) private var scenePhase
  /// How far Tonight is pulled past its top (D154); demos can open pulled. Read only by the sky's
  /// space above (`SkyPull`), so a pull doesn't run this body each frame.
  @State private var pull = SkyPull()
  @Environment(\.skyDemoPull) private var demoPull

  private static let bottomMargin: CGFloat = 28

  /// A composition, not a list (D64): the bar with the pill in it, the state just above the middle
  /// where the eye lands, and the day's strip at the bottom like a horizon (D75). A card or note
  /// floats in the room left over and never moves the state (`HomeLayout`). At accessibility sizes
  /// the screen is one column that scrolls, the state before the pill and any card, so a card can't
  /// push it off the screen (the audit). Either way VoiceOver reads the state before the card.
  var body: some View {
    GeometryReader { proxy in
      ScrollView {
        Group {
          if typeSize.isAccessibilitySize {
            stacked
          } else {
            floating(height: proxy.size.height - Self.bottomMargin)
          }
        }
        .tollGutter()
        .padding(.bottom, Self.bottomMargin)
        .frame(minHeight: proxy.size.height)
        .modifier(
          TonightSkyLayer(
            sky: home.sky,
            screen: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom,
            statusBar: proxy.safeAreaInsets.top, lowPower: lowPower, pull: pull,
            demoPull: demoPull)
        )
        .offset(y: demoPull)
      }
      .onScrollGeometryChange(for: CGFloat.self) { geometry in
        CGFloat(
          Overscroll.pull(
            offset: Double(geometry.contentOffset.y), topInset: Double(geometry.contentInsets.top)))
      } action: { _, now in
        pull.value = now
      }
    }
    .background(TollColor.bg)
    .onAppear { lastNightOpen = lastNightStartsOpen }
    .onDisappear {
      lastNightOpen = false
      // Left while VoiceOver kept a confirmation or the note: the person has moved on (D137).
      if let card = home.band.card, card.fades { faded(card) }
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .background { lastNightOpen = false }
    }
  }

  /// Below accessibility sizes. The sort priorities read the bar, the state, the card, the strip.
  private func floating(height: CGFloat) -> some View {
    HomeLayout(height: height) {
      topBar(withPill: true)
        .accessibilityElement(children: .contain)
        .layoutValue(key: HomeRoleKey.self, value: .bar)
        .accessibilitySortPriority(3)
      heroWords
        .layoutValue(key: HomeRoleKey.self, value: .hero)
        .accessibilitySortPriority(2)
      heroRow
        .layoutValue(key: HomeRoleKey.self, value: .row)
        .accessibilitySortPriority(1.5)
      if !home.band.isEmpty {
        band
          .keepsSkyClear()
          .layoutValue(key: HomeRoleKey.self, value: .note)
          .layoutValue(key: HomeNoteKeepsToStripKey.self, value: home.band.hasLastNight)
          .accessibilitySortPriority(1)
          .transition(.opacity.animation(Motion.stateChange))
      }
      strip.keepsSkyClear().layoutValue(key: HomeRoleKey.self, value: .strip)
    }
    .accessibilityElement(children: .contain)
  }

  /// Accessibility sizes: the state, then the pill and any card, then the strip. The state starts a
  /// fixed 20 pt under the bar, so what comes and goes under it never moves the time (D137).
  private var stacked: some View {
    VStack(alignment: .leading, spacing: 0) {
      topBar(withPill: false)
      VStack(spacing: 0) {
        heroWords
        heroRow
        status.keepsSkyClear().padding(.top, 20)
      }
      .padding(.top, 20)
      Spacer(minLength: 28)
      strip.keepsSkyClear()
    }
  }

  /// The state's words: glyph, eyebrow, the big time and its lines. Tonight's state all day; last
  /// night is a card to review, never the hero (founder, 25 Nov).
  private var heroWords: some View {
    hero(.state)
      .accessibilityElement(children: .contain)
      // Design §2.5: the state line crossfades. Scoped to the state, so a change in the band never
      // animates it (D86).
      .animation(Motion.stateChange, value: home.hero)
  }

  private func hero(_ part: HomeHero.Part) -> HomeHero {
    HomeHero(
      hero: home.hero, eyebrow: home.eyebrow, beforeBed: home.beforeBed, held: home.heldStart,
      place: home.heroPlace, supply: home.supply,
      openDoor: home.nightOffersPause ? { openDoor(home.night) } : nil, lockAgain: lockAgain,
      setNight: home.setNight.map { night -> () -> Void in { openBlock(night) } },
      openHelpers: home.untilBed == nil && !home.helpersInBed ? nil : openHelpers,
      inBed: home.helpersInBed, openDawn: home.startDawn == nil ? nil : openDawn,
      turnOn: turnOn, turnOnScreenTime: turnOnScreenTime, turnBackOn: openPurchase,
      manageSubscription: manageSubscription, checkAgain: checkStore, prices: prices,
      sells: home.sells, offNote: home.offNote, part: part)
  }

  /// What hangs under the state and comes and goes with the time of night: the pauses and the
  /// quiet buttons, the purchase card once Off, the line about another block. Placed after the words,
  /// so none of it moves the time (D137).
  private var heroRow: some View {
    VStack(spacing: 0) {
      hero(.row)
      if let other = home.otherBlock {
        OtherBlockLine(line: other, openDoor: { openDoor(other.block) }, lockAgain: lockAgain)
          .keepsSkyClear()
          .padding(.top, 14)
      }
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .contain)
    .animation(Motion.stateChange, value: home.hero)
  }

  @ViewBuilder private var strip: some View {
    if let timeline = home.timeline {
      DayStrip(timeline: timeline, openBlock: openBlock, initial: snippet)
    }
  }

  /// At accessibility sizes, the free-night pill and the band, both when both apply: without
  /// Always the card used to hide the last free night (#45). The band sits 12 pt under the pill.
  @ViewBuilder private var status: some View {
    if let pill = home.pill {
      PillView(pill: pill, open: openPurchase)
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
    if !home.band.isEmpty {
      band.padding(.top, home.pill == nil ? 4 : 12)
        .transition(.opacity.animation(Motion.stateChange))
    }
  }

  /// Tonight's band (`TonightBand`): one card, and last night's row under it.
  private var band: some View {
    TonightBandView(
      home: home, locationFact: locationFact, lastNightOpen: $lastNightOpen,
      growsUp: !typeSize.isAccessibilitySize,
      actions: TonightBandActions(
        fixLocation: fixLocation, asksAlways: asksAlways, turnOnScreenTime: turnOnScreenTime,
        chooseNightApps: chooseNightApps, openCard: openCard, dismissCard: dismissCard,
        putAwayLastNight: putAwayLastNight, openSky: openSky, openFlow: openFlow,
        notNowFlow: notNowFlow,
        flowShown: flowShown, headsUpSeen: headsUpSeen,
        openNotificationSettings: openNotificationSettings,
        manageSubscription: manageSubscription, faded: faded)
    )
    // Design §2.5: a card fades in place; nothing else moves.
    .animation(Motion.stateChange, value: home.band)
  }

  /// The gear, and the pill centred in the bar, so its coming and going moves nothing; it drops its
  /// segments before it would crowd the gear. At accessibility sizes it's under the state instead.
  private func topBar(withPill: Bool) -> some View {
    ZStack {
      HStack {
        Spacer()
        Button(action: openSettings) {
          Image(symbol: .settings).unredacted()
            .font(.system(size: 20, weight: .regular))
            .foregroundStyle(TollColor.label2)
            .frame(width: TollSpacing.minTapTarget, height: TollSpacing.minTapTarget)
        }
        .accessibilityLabel(Copy.Home.settings)
        .keepsSkyClear()
        .padding(.trailing, -10)
      }
      if withPill, let pill = home.pill {
        ViewThatFits(in: .horizontal) {
          PillView(pill: pill, open: openPurchase)
          PillView(pill: pill, segments: false, open: openPurchase)
        }
        .keepsSkyClear()
        .padding(.horizontal, TollSpacing.minTapTarget)
      }
    }
    .frame(height: TollSpacing.barHeight)
  }
}
