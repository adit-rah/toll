import Foundation
import Promises
import Proof
import SavedFiles
import ShopRules
import Start
import StartKeepers
import Testing

/// The window someone chooses, on a real folder.
@MainActor struct ChosenWindowTests {
  private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  private var file: URL { folder.appending(path: "view.json") }

  private func with(_ body: () async throws -> Void) async throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    try await body()
  }

  private func part() -> ShopKeeper {
    ShopKeeper(PartContext(kept: folder), store: ClosedStore(), cloud: nil)
  }

  private func shown(_ part: ShopKeeper) -> WindowID? {
    guard var now = Pages.moments.first?.now else { return nil }
    now.window = .rooftops
    part.fill(&now)
    return now.window
  }

  private func send(_ command: WindowCommand, to part: ShopKeeper) async -> PartAnswer? {
    await part.carryOut(.window(command), at: .distantPast)
  }

  @Test func theChosenOneIsStillChosenAtTheNextStart() async throws {
    try await with {
      #expect(shown(part()) == .rooftops)
      #expect(await send(.use(.openSea), to: part()) == .done)
      #expect(shown(part()) == .openSea)
      #expect(await send(.choseFree(.plainSky), to: part()) == .done)
      #expect(shown(part()) == .plainSky)
    }
  }

  @Test func oneThatIsNotFreeIsRefused() async throws {
    try await with {
      let kept = part()
      let lake = WindowID(rawValue: "lake")
      #expect(await send(.use(.openSea), to: kept) == .done)
      #expect(await send(.use(lake), to: kept) == nil)
      #expect(await send(.choseFree(lake), to: kept) == nil)
      #expect(shown(kept) == .openSea)
      #expect(shown(part()) == .openSea)
    }
  }

  @Test func aBrokenFileIsRooftopsUntilAChoicePutsItAside() async throws {
    try await with {
      let broken = Data("not a file".utf8)
      try broken.write(to: file)
      let kept = part()
      #expect(shown(kept) == .rooftops)
      #expect(try Data(contentsOf: file) == broken)
      #expect(await send(.use(.openSea), to: kept) == .done)
      #expect(shown(part()) == .openSea)
      #expect(try Data(contentsOf: folder.appending(path: "view.aside-1.json")) == broken)
    }
  }

  @Test func aNewerVersionsFileIsLeftAsItIs() async throws {
    try await with {
      let newer = Data(#"{"schema":9,"value":{"window":"sea"}}"#.utf8)
      try newer.write(to: file)
      let kept = part()
      #expect(shown(kept) == .rooftops)
      #expect(await send(.use(.plainSky), to: kept) == nil)
      #expect(shown(kept) == .rooftops)
      #expect(try Data(contentsOf: file) == newer)
    }
  }

  @Test func noneIsChosenWhileAppsAreLocked() async throws {
    try await with {
      let kept = part()
      #expect(await send(.use(.openSea), to: kept) == .done)
      var night = try #require(Pages.moments.first).now
      night.lock = LockStatus(.due, span: nil, apps: 1, unlocksLeft: 1, version: 1)
      kept.fill(&night)
      #expect(await send(.use(.plainSky), to: kept) == nil)
      #expect(shown(part()) == .openSea)
    }
  }

  @Test func deletingForgetsIt() async throws {
    try await with {
      let kept = part()
      #expect(await send(.use(.openSea), to: kept) == .done)
      try FileManager.default.removeItem(at: file)
      kept.forget()
      #expect(shown(kept) == .rooftops)
    }
  }
}
