import Pages
import Promises
import Testing

@testable import StageRules

/// Between two pages that show the view there's one view, and it moves. Two were seen over each other,
/// each at the height of its own page.
@Suite struct OneViewTests {
  private static let kinds: [Page.Layout] = [.home, .view]
  private static let evening = moment(21)
  private static let night = moment(23, 30, state: nightState)

  private static func page(
    _ id: String, _ layout: Page.Layout, light: Page.SkyLight = .byTheClock, hour: Int? = nil,
    evening: Double? = nil
  ) -> Page {
    Page(
      PageID(id), layout, title: word(id),
      picture: hour.map { .window(moment(12).window, at: TimeOfDay($0)) }, skyLight: light,
      evening: evening)
  }

  private func turned(
    _ from: Page, _ to: Page, _ now: Snapshot, _ later: Snapshot, by movement: Movement = .tilt,
    moving: Bool = false, slides: Bool = true
  ) -> Shown {
    let settings = MoveSettings(reduceMotion: !slides, afterLock: later.lock.isNight)
    var shown = Shown(from, now, leaving: Leaving(Movement.step.motion(settings), back: false))
    shown.turn(to: to, later, leaving: Leaving(movement.motion(settings), back: false))
    _ = shown.arrive(moving: moving)
    return shown
  }

  /// There, back, as the light moves, and once it's still: the lock, its undoing and the morning.
  @Test(arguments: kinds, kinds)
  func everyPairHasOne(from: Page.Layout, to: Page.Layout) {
    let (one, two) = (Self.page("one", from), Self.page("two", to))
    let (evening, night) = (Self.evening, Self.night)
    #expect(night.lock.isNight && !evening.lock.isNight)
    for (now, later) in [(evening, night), (night, evening), (evening, evening), (night, night)] {
      for movement in Movement.allCases {
        let shown = turned(one, two, now, later, by: movement, moving: true)
        #expect(shown.pictures == 0 && shown.viewGoesOn && shown.visit == 1)
      }
    }
    // With Reduce Motion too: it changes in its place, and two were seen at two heights.
    for (now, slides) in [(evening, true), (evening, false), (night, true), (night, false)] {
      let shown = turned(one, two, now, now, slides: slides)
      #expect(shown.pictures == 0 && shown.viewGoesOn)
    }
  }

  /// Another hour, or a light where there was none, can't be the same picture. It fades, and the one
  /// that goes is taken along to the height of the one that comes.
  @Test(arguments: kinds, kinds)
  func whatLooksAnotherFadesAtTheSameHeight(from: Page.Layout, to: Page.Layout) {
    let one = Self.page("one", from)
    let others = [
      Self.page("two", to, hour: 7), Self.page("two", to, light: .absent),
      Self.page("two", to, evening: 1),
    ]
    for other in others {
      let shown = turned(one, other, Self.evening, Self.evening, by: .tilt)
      #expect(shown.viewGoesOn)
      if to == .view || from != to || other.picture != nil { #expect(shown.pictures == 1) }
    }
  }

  @Test func fromAPageForReadingItsThereAtOnce() {
    for kind in Self.kinds {
      let (list, view) = (Self.page("list", .list), Self.page("view", kind))
      for shown in [
        turned(list, view, Self.evening, Self.evening), turned(view, list, Self.night, Self.night),
      ] {
        #expect(!shown.viewGoesOn && shown.pictures == 1)
      }
    }
  }

  /// The words stood on empty ground for two frames, and then the view came.
  @Test func theWordsDontComeBeforeTheirView() {
    for movement in [Movement.tilt, .step, .open, .rise, .dim] {
      let motion = movement.motion(MoveSettings())
      let brings = Leaving(motion, back: true, toView: true, bringsView: true)
      #expect(brings.wordsCome.from > brings.pictureGoes.from)
      #expect(brings.wordsCome.to >= brings.pictureGoes.to && brings.wordsCome.to < 0.35)
      let stays = Leaving(motion, back: true, toView: true)
      #expect(stays.wordsCome == (motion.wordsLeave, motion.seconds))
    }
  }

  /// The page that comes is asked for before it has been measured. Its view stays where the last one
  /// stood, and doesn't start for a third place in between.
  @Test func theViewWaitsForThePageToBeMeasured() {
    let (home, view) = (Self.page("one", .home), Self.page("two", .view))
    for height in [667.0, 852] {
      let room = Room(width: 375, height: height, safeTop: 0, safeBottom: 0, text: .large)
      let measured = MeasuredLand(height - 250, on: home)
      let stood = room.land(measured, on: home)
      #expect(stood.isTonights && stood.begins < measured.begins)
      #expect(room.land(measured, on: view) == stood)
      let own = MeasuredLand(height - 150, on: view)
      #expect(room.land(own, on: view) == own && !own.isTonights)
      // Tonight's land is where it always is, whatever came before.
      #expect(room.land(own, on: home) == stood)
      #expect(room.land(nil, on: view).begins == height && room.land(nil, on: home) == stood)
    }
  }
}
