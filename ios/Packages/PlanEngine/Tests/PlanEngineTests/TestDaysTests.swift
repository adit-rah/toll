import Promises
import Testing

@testable import PlanEngine

struct TestDaysTests {
  private func world() async -> World {
    let world = World(
      lock: FakeLock(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    _ = await world.tell(.coffee, "moreAfterLunch", at: world.at(2, 10))
    return world
  }

  private func day(_ day: Int, _ world: World) -> String {
    let night = world.night(day)
    return "\(night.year)-\(night.month)-\(night.day)"
  }

  private func lines(_ day: Int, _ world: World) -> Set<PlanLineKind> {
    Set(world.planner.tonight(world.night(day))?.lines.map(\.line.kind) ?? [])
  }

  @Test func aTestedLineIsLeftOutOnTheOtherDays() async {
    let world = await world()
    let usual = lines(2, world)
    #expect(usual.isSuperset(of: [.lastCoffee, .dimLights, .lock, .unlock]))
    _ = await world.tell(
      .test, "on", "lastCoffee \(day(3, world))", "dimLights \(day(4, world))",
      at: world.at(2, 18))
    #expect(lines(2, world) == usual)
    #expect(lines(3, world) == usual.subtracting([.lastCoffee]))
    #expect(lines(4, world) == usual.subtracting([.dimLights]))
    #expect(lines(5, world) == usual)
  }

  private func dim(_ day: Int, _ world: World) -> [TimeOfDay?] {
    let lines = world.planner.tonight(world.night(day))?.lines ?? []
    return lines.filter { $0.line.kind == .dimLights }.map(\.line.time)
  }

  @Test func onItsOwnDaysTheTestsTimeIsTheOnlyOne() async throws {
    let world = await world()
    _ = await world.tell(.test, "on", "dimLights \(day(3, world)) 1320", at: world.at(2, 18))
    #expect(dim(2, world) == [.init(22, 40)])
    #expect(dim(3, world) == [.init(22, 0)])
    let moment = try #require(
      world.planner.tonight(world.night(3))?.lines.first { $0.line.kind == .dimLights })
    #expect(moment.at == world.at(3, 22))
    #expect(dim(4, world) == [.init(22, 40)])
    _ = await world.tell(.test, "off", at: world.at(3, 9))
    #expect(dim(3, world) == [.init(22, 40)])
  }

  @Test(arguments: ["lock", "unlock", "alarm"])
  func nothingElseIsMoved(_ line: String) async {
    let world = await world()
    let usual = world.planner.tonight(world.night(3))
    _ = await world.tell(.test, "on", "\(line) \(day(3, world)) 1320", at: world.at(2, 18))
    #expect(world.planner.tonight(world.night(3)) == usual)
  }

  @Test func theyComeBackWhenItEnds() async {
    let world = await world()
    let usual = lines(3, world)
    _ = await world.tell(.test, "on", "lastCoffee \(day(3, world))", at: world.at(2, 18))
    _ = await world.tell(.test, "off", at: world.at(3, 9))
    #expect(lines(3, world) == usual)
  }

  @Test(arguments: ["lock", "unlock", "alarm", "goOutside", "reminder", "nothing"])
  func nothingElseCanBeLeftOut(_ line: String) async {
    let world = await world()
    let usual = lines(3, world)
    _ = await world.tell(.test, "on", "\(line) \(day(3, world))", at: world.at(2, 18))
    #expect(lines(3, world) == usual)
  }

  @Test(arguments: [
    "", "lastCoffee", "lastCoffee soon", "lastCoffee 2026-13-1", "lastCoffee 1-2-3-4",
    "lastCoffee 2026-12-31 1440", "lastCoffee 2026-12-31 ten", "lastCoffee 2026-12-31 10 pm",
  ])
  func whatCannotBeReadChangesNothing(_ told: String) {
    #expect(TestDays.hides([told]).isEmpty && TestDays.times([told]).isEmpty)
  }
}
