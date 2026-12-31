#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI
  import Words

  #if canImport(UIKit)
    import UIKit
  #endif

  /// Draws the page someone is on, runs its feature and moves between pages.
  public struct StageView<Window: View>: View {
    let host: any StageHost
    private let window: (StageBackdrop) -> Window
    private let look: (StageBackdrop, CGSize) -> SkyLook?
    /// A page asked for from outside, by a widget or a notification. The stage empties it once the
    /// page is open, so the same one can be asked for again.
    @Binding private var opened: PageID?

    @State var journey: Journey?
    /// What's drawn. It comes after the journey, and is changed by `draw` and `move` alone.
    @State var shown: Shown
    @State var turnedOver = 0
    @State var faded = false
    @State var pulled = 0.0
    /// How far the page has gone to the right with the finger, and whether a finger is taking it.
    @State var draggedBack = 0.0
    @State var draggingBack = false
    /// The page the finger came down on, and how many drags there have been.
    @State var draggedFrom = 0
    @State var drags = 0
    /// A page is on its way in.
    @State var arriving = false
    @State var finger = Finger()
    /// Anything someone does, so the 30 seconds start again.
    @State var touches = 0
    /// The moment the window is playing, until it's over.
    @State var playing: PictureMoment?
    /// The taps that have no answer yet.
    @State var between = Between()
    /// Counts the pages someone has moved between.
    @State var turn = 0
    /// What the host's revision was when it was last read.
    @State var caughtUp: Int?
    /// Measured from the page on show, so the window can keep its light and land clear of it.
    @State private var sky = SkyFrames()
    @State var rearranging = Rearranging()
    @State var felt = Felt()

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) var voiceOver
    @Environment(\.scenePhase) private var scenePhase

    public init(
      features: FeatureList, start: PageID, host: any StageHost,
      opened: Binding<PageID?> = .constant(nil),
      sky: @escaping (StageBackdrop, CGSize) -> SkyLook? = { _, _ in nil },
      @ViewBuilder window: @escaping (StageBackdrop) -> Window
    ) {
      let now = host.snapshot()
      self.host = host
      self.window = window
      look = sky
      _opened = opened
      let journey = Journey(features, at: start, now)
      _journey = State(initialValue: journey)
      let leaving = Leaving(Movement.step.motion(MoveSettings()), back: false)
      _shown = State(initialValue: Shown(journey?.page(now), now, leaving: leaving))
      LookFonts.register()
    }

    var page: Page? { shown.page }
    var now: Snapshot { shown.now }
    var visit: Int { shown.visit }
    var pageID: PageID { journey?.pageID ?? .tonight }
    var light: LightLevel { page.map { .of($0, now) } ?? .evening }

    public var body: some View {
      GeometryReader { space in
        let room = Room(
          width: space.size.width, height: space.size.height, safeTop: space.safeAreaInsets.top,
          safeBottom: space.safeAreaInsets.bottom, text: TextSize(typeSize))
        if let page {
          screen(page, room)
        }
      }
      .overlay {
        if WindowLife.dimsScreens(now) {
          Color.black.opacity(StageNumbers.dimShade).ignoresSafeArea().allowsHitTesting(false)
        }
      }
      .overlay { if faded { black } }
      .sensoryFeedback(trigger: felt) { $1.isRefusal ? .warning : .selection }
      .simultaneousGesture(TapGesture().onEnded { touches += 1 })
      .environment(\.atWork, between.atWork)
      // Every tap can bring a countdown with it, so the clock is set again.
      .task(id: [visit, touches]) { await keepTime() }
      .task(id: [visit, touches]) { await waitAlone() }
      .onAppear { if light.isNight { host.dimScreen() } }
      .onChange(of: light.isNight) { if light.isNight { host.dimScreen() } }
      .onChange(of: page.map(Controls.init)) { controlsSlid(from: $0, to: $1) }
      .onChange(of: scenePhase) { if scenePhase == .active { cameBack() } }
      .onChange(of: opened, initial: true) { openAsked() }
      .onChange(of: shown.asked) { arrive() }
      .task(id: host.revision) { await catchUp() }
      .task(id: playing?.from) { await finishPlaying() }
      .onChange(of: journey?.pageID, initial: true) { _, page in
        if let page { host.saw(.page(page)) }
      }
      #if canImport(UIKit)
        .onReceive(
          NotificationCenter.default.publisher(for: UIAccessibility.elementFocusedNotification)
        ) { _ in touches += 1 }
      #endif
    }

    private func openAsked() {
      guard let asked = opened else { return }
      opened = nil
      move(MoveCause(fromOutside: true)) { $0.go(asked, now) }
    }

    /// Whether the page has its view over the land. Words that need the room of it are read without one.
    private func hasView(_ page: Page, _ room: Room) -> Bool {
      if page.light == .paper || room.text.dropsPicture { return false }
      return switch page.layout {
      case .home: true
      case .view: sky.landBegins.map { $0 >= room.highestLand(page) } ?? false
      case .list: false
      }
    }

    /// Dark words on a day sky and on paper need a dark status bar, whatever the phone is set to.
    private func darkWords(_ page: Page, _ room: Room) -> Bool {
      // With no view the words are on the page's own color, which only paper makes pale.
      guard hasView(page, room) else { return light == .paper }
      return skyLook(page, room).map { $0.ink == .dark } ?? (light == .day)
    }

    /// Words on the sky take the ink the window asks for.
    private func onSky(_ page: Page, _ room: Room, _ context: Context) -> Color {
      guard hasView(page, room) else { return context.ink }
      return switch skyLook(page, room)?.ink {
      case .light: Colors.text.color
      case .dark: Colors.textOnDaySky.color
      case .locked: Hour.locked.text.color
      case nil: context.light == .day ? Colors.textOnDaySky.color : context.ink
      }
    }

    private func context(_ page: Page, _ room: Room) -> Context {
      Context(
        light: .of(page, now), palette: LightLevel.of(page, now).palette(page, skyLook(page, room)),
        layout: page.layout, text: room.text, width: room.between,
        screen: room.screen, now: now, stepsTimes: page.stepsTimes, slides: settings.slides,
        send: { [drawn = page.id] in send($0, from: drawn) },
        follow: { follow($0) },
        scrolledTo: journey?.scrolled ?? 0,
        scrolled: { [drawn = page.id] in
          touches += 1
          if drawn == pageID { journey?.scrolled = $0 }
        },
        turnedOver: turnedOver,
        pull: { [visit] in pull($0, ended: $1, from: visit) },
        window: { picture, moves, words, buttons in
          let backdrop = StageBackdrop(
            picture: picture, snapshot: now, moves: moves, thumbnail: true, words: words,
            buttons: buttons)
          return AnyView(window(backdrop))
        },
        widget: {
          AnyView(window(StageBackdrop(picture: nil, snapshot: now, thumbnail: true, widget: $0)))
        })
    }

    private func screen(_ page: Page, _ room: Room) -> some View {
      let context = context(page, room)
      let passes = shown.leaving.motion.transition(back: shown.leaving.back)
      return ZStack(alignment: .bottom) {
        ZStack {
          PageView(
            page: page, room: room, context: context, leave: { if !draggingBack { takeWayOut() } },
            onSky: onSky(page, room, context),
            frames: Binding(
              get: { sky },
              // A page on its way out is measured too, and says nothing about the one that came.
              set: { [visit] new in if visit == self.visit { follow { sky = new } } })
          )
          .offset(x: draggedBack)
          .id(visit)
          .transition(passes)
          holding(page, room)
        }
        .leaves(
          BackDrag.leads(from: page), began: beginDragBack, moved: dragBack,
          ended: { endDragBack($0, width: room.width) }, scrubbed: takeWayOut)
        if let tab = page.tab {
          TabBar(current: tab, ink: context.ink, show: show)
            .frame(height: Metrics.Tabs.height)
            .padding(.horizontal, room.underTabs)
            .padding(.bottom, room.underTabs)
            .ignoresSafeArea(.container, edges: .bottom)
            // It belongs to the page that goes.
            .transition(passes)
        }
      }
      .watchesFinger { cameDown($0, at: $1) }
      .background(alignment: .top) {
        ZStack(alignment: .top) { behind(page, room, context) }.ignoresSafeArea()
      }
      .preferredColorScheme(darkWords(page, room) ? .light : .dark)
      // Awake at night the clock at the top would be the brightest thing, and would say the time.
      .statusBarHidden(context.light == .awake)
    }

    /// What the window behind this page is asked to draw.
    private func backdrop(_ page: Page, _ room: Room) -> StageBackdrop {
      let isHome = page.layout == .home
      let land = isHome ? room.tonight(sky.landBegins) : sky.landBegins ?? room.screen
      let nearHouse = land - Metrics.View.skyline >= Metrics.View.houseNeeds
      return StageBackdrop(
        picture: NightPicture.shown(page.picture, night: light.isNight), snapshot: now,
        pulled: pulled, moves: WindowLife.moves(page),
        words: isHome ? sky.words : [],
        horizon: land - (nearHouse ? Metrics.View.skyline : Metrics.View.skylineAlone),
        home: page.id == .tonight, arriving: playing, clearTop: room.clear(page),
        landBegins: land, holdsStill: isHome, skyLight: page.skyLight, evening: page.evening,
        afterLock: light.isNight)
    }

    private func skyLook(_ page: Page, _ room: Room) -> SkyLook? {
      guard hasView(page, room) else { return nil }
      return look(backdrop(page, room), CGSize(width: room.width, height: room.screen))
    }

    /// The page's color, and its view or its air. While it shows the same it isn't replaced, so it stays
    /// in sight the whole way. Another one is there at once and the old one fades off it (`Shown`):
    /// nothing slides, and no part of it is seen arriving after the rest.
    private func behind(_ page: Page, _ room: Room, _ context: Context) -> some View {
      let land = context.palette.ground.color
      return ZStack(alignment: .top) {
        land
        if hasView(page, room) {
          let backdrop = backdrop(page, room)
          window(backdrop).frame(width: room.width, height: room.screen)
          if NightPicture.isShaded(page.picture, night: context.night) {
            land.opacity(StageNumbers.nightShade)
          }
          LandGround(color: land, begins: backdrop.landBegins ?? room.screen)
        } else {
          Air(color: context.palette.air.color, ground: land)
        }
      }
      .id(shown.pictures)
      .transition(
        .asymmetric(
          insertion: .identity, removal: .opacity.animation(shown.leaving.motion.pictureGoes))
      )
      .zIndex(-Double(shown.pictures))
    }

    /// The clear sky between the words and what hangs under it: held, it opens Windows.
    @ViewBuilder private func holding(_ page: Page, _ room: Room) -> some View {
      let top = sky.wordsEnd ?? room.safeTop
      let bottom = hasView(page, room) ? sky.landBegins ?? 0 : 0
      if let windows = WindowLife.held(page, now), bottom - top >= Metrics.tap {
        let open = {
          felt.feel(atNight: light.isNight)
          move(MoveCause(tab: journey?.tab)) { $0.go(windows, now) }
        }
        Color.clear
          .contentShape(Rectangle())
          // No more than that: a fixed height makes the page as tall as the screen, and the tab bar
          // is pushed off it.
          .frame(maxHeight: bottom - top)
          // iPhone's own hold: it answers at half a second, and lets go of a finger that strays.
          .onLongPressGesture(perform: open)
          .accessibilityElement()
          .accessibilityLabel(StageWords().windows.voice)
          .accessibilityAddTraits(.isButton)
          .accessibilityAction(.default, open)
          .padding(.top, max(0, top - room.safeTop))
          .frame(maxHeight: .infinity, alignment: .top)
      }
    }

    private var black: some View {
      BlackOver {
        faded = false
        touches += 1
      }
    }
  }
#endif
