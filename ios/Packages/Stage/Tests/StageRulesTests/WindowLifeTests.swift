import Foundation
import Look
import Promises
import StandIns
import Testing

@testable import StageRules

@Suite struct WindowLifeTests {
  private func span(_ now: Snapshot) throws -> Span { try #require(now.lock.span) }

  private func at(_ now: Snapshot, _ date: Date) -> Snapshot {
    var now = now
    now.now = date
    return now
  }

  @Test func appsLockingIsSeenOnlyAsItHappens() throws {
    let locked = moment(23, 30, state: nightState)
    let lock = try span(locked).lock
    let before = at(moment(22), lock - 20)
    let played = PictureMoment.between(before, at(locked, lock + 1))
    #expect(played?.kind == .set)
    #expect(played?.from == lock - 20)
    // Coming back half an hour later, or looking again once it's locked.
    #expect(PictureMoment.between(before, at(locked, lock + 1800)) == nil)
    #expect(PictureMoment.between(at(locked, lock + 1), at(locked, lock + 2)) == nil)
  }

  /// An evening went to night in one frame: a second before a lock by hand its own sky is all but dark.
  @Test func lockedEarlyByHandItStartsFromTheEveningOnShow() throws {
    let evening = moment(20)
    var locked = at(moment(23, 30, state: nightState), evening.now)
    let night = try span(locked)
    locked.lock = LockStatus(
      nightState, span: Span(lock: evening.now, unlock: night.unlock), apps: 3, unlocksLeft: nil,
      version: 1)
    let played = try #require(PictureMoment.between(evening, locked, pulled: 90))
    #expect(played.kind == .set && played.from == evening.now - 1)
    #expect(played.span == evening.lock.span && played.span != locked.lock.span)
    #expect(played.pulled == 90)
  }

  @Test func daylightComesUpOnTheFirstLookInTheMorningAndNoOther() throws {
    let evening = moment(22)
    let night = try span(evening)
    let morning = at(moment(8), night.unlock + 3600)
    let played = PictureMoment.between(evening, morning)
    #expect(played?.kind == .rise)
    #expect(played?.from == night.unlock - 1)
    #expect(PictureMoment.between(morning, at(morning, morning.now + 60)) == nil)
    #expect(PictureMoment.between(evening, at(morning, night.unlock + 8 * 3600)) == nil)
  }

  @Test func theSmallLifeMovesWhereAWindowIsChosen() {
    #expect(WindowLife.moves(page(.home, id: "tonight")))
    #expect(WindowLife.moves(page(.above, id: "windows")))
    #expect(WindowLife.moves(page(.whole, id: "window-view")))
    #expect(!WindowLife.moves(page(.list, id: "settings")))
  }

  @Test func movingDetailsOffStopsIt() {
    #expect(WindowLife.alive(true, movingDetails: true, lowPower: false))
    #expect(!WindowLife.alive(true, movingDetails: false, lowPower: false))
    #expect(!WindowLife.alive(true, movingDetails: true, lowPower: true))
  }

  @Test func holdingThePictureOpensWindowsButNotAtNight() {
    let tonight = page(.home, id: "tonight")
    #expect(WindowLife.held(tonight, moment(18)) == PageID("windows"))
    #expect(WindowLife.held(tonight, moment(1, 30, state: nightState)) == nil)
    #expect(WindowLife.held(page(.list, id: "settings"), moment(18)) == nil)
  }

  @Test func screensGetDarkerAtTheDimLightsTime() throws {
    let evening = moment(18)
    let dim = try #require(evening.tonight?.lines.first { $0.line.kind == .dimLights }?.at)
    #expect(!WindowLife.dimsScreens(at(evening, dim - 60)))
    #expect(WindowLife.dimsScreens(at(evening, dim + 60)))
  }
}
