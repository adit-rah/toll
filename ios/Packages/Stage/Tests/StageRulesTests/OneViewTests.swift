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
    _ = shown.arrive(moving: moving, slides: slides)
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
    for now in [evening, night] {
      let shown = turned(one, two, now, now)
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

  /// Someone who asked for less motion gets a fade, and nothing slides.
  @Test func withReduceMotionNothingSlides() {
    let (one, two) = (Self.page("one", .view), Self.page("two", .home))
    let shown = turned(one, two, Self.night, Self.night, slides: false)
    #expect(!shown.viewGoesOn && shown.pictures == 1)
  }
}
