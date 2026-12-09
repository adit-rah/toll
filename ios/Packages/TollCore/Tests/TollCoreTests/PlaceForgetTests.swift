import Foundation
import Testing

@testable import TollCore

/// D130: a place no block uses, stored or held, is forgotten with its presence, so iOS stops watching
/// it and it no longer counts toward the 20.
struct PlaceForgetTests {
  let study = BlockID("study")

  func withStudy() -> DuskState {
    var s = setUp()
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    arrive(&s, libraryPlace, date(2026, 11, 17, 8))
    return s
  }

  @Test func deletingABlockForgetsItsPlace() {
    var s = withStudy()
    #expect(apply(.deleteBlock(study), &s, date(2026, 11, 17, 8)) == nil)
    #expect(s.places == [homePlace])
    #expect(s.presence[libraryPlace.id] == nil)
    #expect(run(&s, date(2026, 11, 17, 8), .edit).places == [homePlace])
  }

  @Test func aPlaceAnotherBlockUsesStays() {
    var s = withStudy()
    var gym = studyBlock()
    gym.id = BlockID("gym")
    gym.name = "Gym"
    gym.schedule = .everyDay(TimeWindow(start: time(18), end: time(19)))
    #expect(apply(.saveBlock(gym), &s, date(2026, 11, 17, 8)) == nil)
    #expect(apply(.deleteBlock(study), &s, date(2026, 11, 17, 8)) == nil)
    #expect(s.places.contains(libraryPlace))
  }

  @Test func movingABlockAnywhereForgetsItsPlace() {
    var s = withStudy()
    var anywhere = studyBlock()
    anywhere.place = nil
    #expect(apply(.saveBlock(anywhere), &s, date(2026, 11, 17, 8)) == nil)
    #expect(s.places == [homePlace])
  }

  /// A block that's on keeps its place until it ends (B-3); then the held delete lets it go.
  @Test func aHeldDeleteForgetsThePlaceWhenTheBlockEnds() {
    var s = withStudy()
    run(&s, date(2026, 11, 17, 10))
    #expect(s.runtime.active[study] != nil)
    #expect(apply(.deleteBlock(study), &s, date(2026, 11, 17, 10)) == nil)
    #expect(s.places.contains(libraryPlace))
    run(&s, date(2026, 11, 17, 17), .windowEnd)
    #expect(s.places == [homePlace])
    #expect(s.presence[libraryPlace.id] == nil)
  }

  /// A held edit to another place keeps both until the block ends, then forgets the old one.
  @Test func aHeldMoveKeepsBothUntilTheEnd() {
    var s = withStudy()
    run(&s, date(2026, 11, 17, 10))
    let cafe = Place(
      id: PlaceID("cafe"), name: "Cafe", latitude: 51.51, longitude: -0.1, radiusMeters: 150)
    #expect(apply(.savePlace(cafe), &s, date(2026, 11, 17, 10)) == nil)
    var moved = studyBlock()
    moved.place = cafe.id
    #expect(apply(.saveBlock(moved), &s, date(2026, 11, 17, 10)) == nil)
    #expect(s.places.contains(libraryPlace) && s.places.contains(cafe))
    run(&s, date(2026, 11, 17, 17), .windowEnd)
    #expect(!s.places.contains(libraryPlace))
    #expect(s.places.contains(cafe))
  }

  /// A new block's place is saved before the block: a wake in between mustn't forget it.
  @Test func aNewPlaceWaitsForItsBlock() {
    var s = setUp()
    #expect(apply(.savePlace(libraryPlace), &s, date(2026, 11, 17, 8)) == nil)
    run(&s, date(2026, 11, 17, 8), .edit)
    #expect(s.places.contains(libraryPlace))
    #expect(apply(.saveBlock(studyBlock()), &s, date(2026, 11, 17, 8)) == nil)
    #expect(s.places.contains(libraryPlace))
  }

  /// "Use anywhere" keeps Home (set-home.md); only other blocks' places are let go.
  @Test func useAnywhereKeepsHome() {
    var s = setUp()
    #expect(apply(.useAnywhere, &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.places == [homePlace])
    #expect(s.presence[homePlace.id] != nil)
  }

  /// Deleting and adding blocks never fills the 20.
  @Test func placesDontPileUp() {
    var s = setUp()
    for index in 0..<25 {
      let place = Place(name: "Place \(index)", latitude: 51.5, longitude: -0.1, radiusMeters: 150)
      #expect(apply(.savePlace(place), &s, date(2026, 11, 17, 8)) == nil)
      var block = studyBlock()
      block.place = place.id
      #expect(apply(.saveBlock(block), &s, date(2026, 11, 17, 8)) == nil)
      #expect(apply(.deleteBlock(block.id), &s, date(2026, 11, 17, 8)) == nil)
    }
    #expect(s.places == [homePlace])
  }
}
