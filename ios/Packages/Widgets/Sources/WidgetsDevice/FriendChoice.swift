#if canImport(AppIntents) && os(iOS)
  import AppIntents
  import Foundation
  import WidgetRules
  import Words

  /// Who the small Friends widget shows: whoever is most in touch, or one person.
  public struct FriendChoice: AppEntity {
    public static let typeDisplayRepresentation: TypeDisplayRepresentation = "Friend"
    public static let defaultQuery = FriendChoices()
    static let mostInTouch = FriendChoice(id: "most", name: "Most in touch")

    public let id: String
    let name: String

    public var displayRepresentation: DisplayRepresentation {
      DisplayRepresentation(title: "\(name)")
    }
  }

  public struct FriendChoices: EntityQuery {
    public init() {}

    public func entities(for identifiers: [String]) async throws -> [FriendChoice] {
      all().filter { identifiers.contains($0.id) }
    }

    public func suggestedEntities() async throws -> [FriendChoice] { all() }

    public func defaultResult() async -> FriendChoice? { .mostInTouch }

    private func all() -> [FriendChoice] {
      let unnamed = FriendsWords(name: .current).friend.text
      let friends = WidgetFiles.friends()?.friends ?? []
      return [.mostInTouch]
        + friends.map {
          FriendChoice(id: $0.id.uuidString, name: $0.name.isEmpty ? unnamed : $0.name)
        }
    }
  }

  public struct FriendsChoiceIntent: WidgetConfigurationIntent {
    public static let title: LocalizedStringResource = "Friends"

    @Parameter(title: "Friends") public var friend: FriendChoice?

    public init() {}
  }
#endif
