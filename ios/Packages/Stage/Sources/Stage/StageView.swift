#if canImport(SwiftUI)
  import Look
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
    @State var now: Snapshot
    @State var motion = Movement.step.motion(MoveSettings())
    @State var visit = 0
    @State var turnedOver = 0
    @State var goingBack = false
    /// A change that waits for the page on show to hear how it leaves.
    @State var handover = Handover<@MainActor () -> Void>()
    @State var faded = false
    @State var pulled = 0.0
    /// How far the page has gone to the right with the finger, and whether a finger is taking it.
    @State var draggedBack = 0.0
    @State var draggingBack = false
    @State private var held: HeldPicture?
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
    @State var underway = Underway()
    /// The page a tap was made on, until its answer brings the next.
    @State var between = Between()
    @State var turned = 0
    /// Buttons that have been at it for long enough to say so.
    @State var atWork: Set<String> = []
    /// Counts the pictures that gave way to another, height and ground with it.
    @State var pictures = 0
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
      _now = State(initialValue: now)
      _journey = State(initialValue: Journey(features, at: start, now))
      LookFonts.register()
    }

    var page: Page? { between.page(journey?.page(now)) }
    var pageID: PageID { journey?.pageID ?? .tonight }
    var light: LightLevel { page.map { .of($0, now) } ?? .lists }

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
      .environment(\.pastTheLine, LockDrag(pulled).pastTheLine)
      .environment(\.atWork, atWork)
      // Every tap can bring a countdown with it, so the clock is set again.
      .task(id: [visit, touches]) { await keepTime() }
      .task(id: [visit, touches]) { await waitAlone() }
      .onAppear { if light.isNight { host.dimScreen() } }
      .onChange(of: light.isNight) { if light.isNight { host.dimScreen() } }
      .onChange(of: page.map(Controls.init)) { controlsSlid(from: $0, to: $1) }
      .onChange(of: scenePhase) { if scenePhase == .active { cameBack() } }
      .onChange(of: opened, initial: true) { openAsked() }
      .onChange(of: Leaving(motion, back: goingBack, turned: turned), initial: true) {
        handover.take($1)?()
      }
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

    /// Dark words on a day sky and on paper need a dark status bar, whatever the phone is set to.
    private func darkWords(_ page: Page, _ room: Room) -> Bool {
      // With no picture the words are on the page's own color, which only paper makes pale.
      guard room.pictureHeight(page) > 0 else { return light == .paper }
      if let sky = skyLook(page, room) { return sky.ink == .dark }
      return light == .day
    }

    private func context(_ page: Page, _ room: Room) -> Context {
      Context(
        light: .of(page, now), layout: page.layout, text: room.text, width: room.between,
        screen: room.screen, now: now, slides: settings.slides,
        send: { [drawn = page.id] in send($0, from: drawn) },
        follow: { follow($0) },
        scrolled: { touches += 1 },
        turnedOver: turnedOver,
        pull: { pull($0, ended: $1) },
        window: { picture, moves, words, buttons in
          let backdrop = StageBackdrop(
            picture: picture, snapshot: now, moves: moves, thumbnail: true, words: words,
            buttons: buttons)
          return AnyView(window(backdrop))
        })
    }

    private func screen(_ page: Page, _ room: Room) -> some View {
      let context = context(page, room)
      return VStack(spacing: 0) {
        ZStack {
          PageView(
            page: page, room: room, context: context, leave: { if !draggingBack { takeWayOut() } },
            ink: skyLook(page, room)?.ink,
            frames: Binding(get: { sky }, set: { new in follow { sky = new } })
          )
          .offset(x: draggedBack)
          .id(visit)
          .transition(motion.transition(back: goingBack))
          holding(page, room)
        }
        .leaves(
          BackDrag.leads(from: page), began: beginDragBack, moved: dragBack,
          ended: { endDragBack($0, width: room.width) }, scrubbed: takeWayOut)
        if let tab = page.tab {
          TabBar(current: tab, ink: context.ink, show: show)
            .padding(.bottom, room.safeBottom > 0 ? -12 : 4)
            // It belongs to the page that goes.
            .transition(motion.transition(back: goingBack))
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
      let onSky = page.layout == .home || page.layout == .whole
      let top = page.layout == .home ? sky.anchoredTop : nil
      return StageBackdrop(
        picture: NightPicture.shown(page.picture, night: light.isNight), snapshot: now,
        pulled: pulled, moves: WindowLife.moves(page),
        words: onSky ? sky.words : [],
        horizon: top.map { $0 - StageNumbers.landAboveList }, home: page.id == .tonight,
        arriving: playing, clearTop: room.safeTop + StageNumbers.topInset)
    }

    private func skyLook(_ page: Page, _ room: Room) -> SkyLook? {
      let height = room.pictureHeight(page)
      guard height > 0 else { return nil }
      return look(backdrop(page, room), CGSize(width: room.width, height: height))
    }

    /// The page's color, and the picture where the layout has one. It isn't replaced between pages of
    /// one layout, so it stays in sight the whole way. In another layout a new one is there at once and
    /// the old one fades off it: nothing slides, and no part of it is seen arriving after the rest.
    private func behind(_ page: Page, _ room: Room, _ context: Context) -> some View {
      let height = room.pictureHeight(page)
      // Under a picture it's the window's own color, carried down.
      let ground =
        skyLook(page, room)?.ground?.color ?? NearLand.color(context.light)
      let land = context.palette.page?.color ?? ground
      return ZStack(alignment: .top) {
        land
        if height > 0 {
          window(backdrop(page, room))
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay(alignment: .bottom) {
              if page.layout == .above {
                LinearGradient(
                  colors: [land.opacity(0), land], startPoint: .top, endPoint: .bottom
                )
                .frame(height: Metrics.Page.pictureFade)
              }
            }
            .clipped()
        }
        if height > 0, NightPicture.isShaded(page.picture, night: context.night) {
          land.opacity(StageNumbers.nightShade).frame(height: height)
        }
        if page.layout == .home, height > 0, let end = sky.wordsEnd, let top = sky.anchoredTop,
          Fit.listNeedsGround(wordsEnd: end, listTop: top)
        {
          ListGround(color: ground, listTop: top)
        }
      }
      .id(pictures)
      .transition(.asymmetric(insertion: .identity, removal: .opacity))
      .zIndex(-Double(pictures))
    }

    /// The clear sky between the words and what hangs under it: held, it opens Windows.
    @ViewBuilder private func holding(_ page: Page, _ room: Room) -> some View {
      let top = sky.wordsEnd ?? room.safeTop
      // A page with nothing hung under the sky has its buttons there, and they're not to be covered.
      let bottom = min(
        sky.anchoredTop ?? .infinity, sky.buttonsTop ?? .infinity, room.pictureHeight(page))
      if let windows = WindowLife.held(page, now), bottom - top >= Metrics.tap {
        let open = { move(MoveCause(tab: journey?.tab)) { $0.go(windows, now) } }
        Color.clear
          .contentShape(Rectangle())
          // No more than that: a fixed height makes the page as tall as the screen, and the tab bar
          // is pushed off it.
          .frame(maxHeight: bottom - top)
          .gesture(
            DragGesture(minimumDistance: 0)
              .onChanged { press($0) }
              .onEnded {
                press($0)
                if held?.opens(lifted: $0.time) == true { open() }
                held = nil
              }
          )
          .accessibilityElement()
          .accessibilityLabel(StageWords().windows.voice)
          .accessibilityAddTraits(.isButton)
          .accessibilityAction(.default, open)
          .padding(.top, max(0, top - room.safeTop))
          .frame(maxHeight: .infinity, alignment: .top)
      }
    }

    private func press(_ finger: DragGesture.Value) {
      let from = finger.startLocation
      if held?.began(x: from.x, y: from.y) != true {
        held = HeldPicture(x: from.x, y: from.y, at: finger.time)
      }
      held?.moved(x: finger.translation.width, y: finger.translation.height)
    }

    private var black: some View {
      BlackOver {
        faded = false
        touches += 1
      }
    }
  }
#endif
