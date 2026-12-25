#if os(iOS)
  import Foundation
  import LockRules
  @preconcurrency import ManagedSettings

  /// What iPhone gives for the apps someone chose, as the lock keeps it.
  public struct ChosenApps: Codable, Equatable, Sendable {
    public var apps: Set<ApplicationToken>
    public var sites: Set<WebDomainToken>
    public var groups: Set<ActivityCategoryToken>

    public init(
      apps: Set<ApplicationToken>, sites: Set<WebDomainToken>, groups: Set<ActivityCategoryToken>
    ) {
      self.apps = apps
      self.sites = sites
      self.groups = groups
    }

    public init?(_ data: Data?) {
      guard let data, let kept = try? JSONDecoder().decode(Self.self, from: data) else {
        return nil
      }
      self = kept
    }

    public var data: Data? { try? JSONEncoder().encode(self) }
    public var count: Int { apps.count + sites.count + groups.count }
  }
#endif
