import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Someone who sleeps 7 hours 20 and locks at 11:10, so a lock at midnight leaves them 7.
private func typed() async -> World {
  let world = World()
  _ = await world.planner.send(
    .usualTimes(asleep: .init(23, 40), awake: .init(7), weekend: false), at: world.at(0, 13))
  return world
}

private func ask(_ world: World, _ day: Int, eventEnds: Date?, startsAt: Date? = nil) -> PlanOffer?
{
  let now = world.at(day, 18)
  world.planner.calendarTimes(lastEnd: eventEnds, firstStart: startsAt, at: now)
  return world.planner.offer(at: now)
}

struct ForOneNight {
  @Test func aLateEventIsAskedAboutEvenIfItShortensTheNight() async throws {
    let world = await typed()
    let usual = world.lock.usual()
    let sent = world.lock.sent.count
    let offer = try #require(ask(world, 2, eventEnds: world.at(2, 23, 30)))
    #expect(offer.change == .lateEvent(lock: world.at(3, 0)))
    #expect(world.lock.sent.count == sent)
    _ = await world.planner.send(.answer(offer.id, yes: true), at: world.at(2, 18))
    #expect(world.lock.sent.last == .tonight(Span(lock: world.at(3, 0), unlock: world.at(3, 7))))
    #expect(world.lock.usual() == usual)
    let next = try #require(world.planner.tonight(world.night(3)))
    #expect(next.change == nil)
    #expect(next.lines.first { $0.line.kind == .lock }?.at == world.at(3, 23, 10))
  }

  @Test func theLockGoesThreeHoursLaterAtMost() async {
    let world = await typed()
    #expect(
      ask(world, 2, eventEnds: world.at(3, 1, 40))?.change == .lateEvent(lock: world.at(3, 2, 10)))
    #expect(ask(world, 2, eventEnds: world.at(3, 1, 45)) == nil)
  }

  @Test func twoLateNightsAreTwoQuestions() async throws {
    let world = await typed()
    let first = try #require(ask(world, 2, eventEnds: world.at(2, 23, 30)))
    _ = await world.planner.send(.answer(first.id, yes: false), at: world.at(2, 18))
    let second = try #require(ask(world, 3, eventEnds: world.at(3, 23, 30)))
    #expect(second.id != first.id)
    #expect(second.change == .lateEvent(lock: world.at(4, 0)))
  }

  @Test func anEarlyStartNeverShortensTheNight() async throws {
    let world = await typed()
    let offer = try #require(ask(world, 2, eventEnds: nil, startsAt: world.at(3, 7, 0)))
    guard case .earlyStart(let span) = offer.change else {
      Issue.record("offered \(offer.change)")
      return
    }
    let asUsual = Span(lock: world.at(2, 23, 10), unlock: world.at(3, 7))
    #expect(span.minutes >= asUsual.minutes)
    #expect(span.lock < asUsual.lock)
  }
}

struct AskedToForget {
  @Test(
    arguments: [PlanStored.unreadable, .data(Data("not a plan".utf8))],
    [PlanCommand.startOver, .forgetEverything])
  func aFileNobodyCanReadIsDeleted(_ stored: PlanStored, _ command: PlanCommand) async {
    let world = World(store: FakeStore(stored))
    #expect(await world.planner.send(command, at: world.at(0, 12)) == .done)
    #expect(world.store.read() == .nothing)
    #expect(world.planner.writable)
  }

  @Test(arguments: [PlanStored.unreadable, .data(Data("not a plan".utf8))])
  func nothingElseTouchesIt(_ stored: PlanStored) async {
    let world = World(store: FakeStore(stored))
    let now = world.at(0, 12)
    for command in [PlanCommand.forget(fact: "asleep"), .add(.alarm), .set(.ill, true)] {
      #expect(await world.planner.send(command, at: now) == .notApplied(.readOnly))
    }
    _ = world.planner.plan(at: now)
    world.planner.calendarTimes(lastEnd: now, firstStart: nil, at: now)
    #expect(world.store.read() == stored)
  }
}
