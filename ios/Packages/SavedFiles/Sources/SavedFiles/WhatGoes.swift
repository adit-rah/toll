/// An item in the Keychain, by the names the Keychain has for it.
public struct KeychainName: Sendable, Hashable {
  public let service: String?
  public let account: String?
  /// In iCloud Keychain, where the person's other iPhones use it too.
  public let isSynced: Bool

  public init(service: String?, account: String?, isSynced: Bool) {
    self.service = service
    self.account = account
    self.isSynced = isSynced
  }
}

/// What "Delete everything" takes from the Keychain.
///
/// What the box has in iCloud is what the iPhone that holds it opens it with. The post office erases it
/// once the server has closed the box or says it's gone, and it's never taken from here, whatever this
/// iPhone believes. So a deleting that stops anywhere and starts over can't break the other iPhone.
extension Saved {
  /// `keepingBox` while the server hasn't answered: closing the box takes this iPhone's own key too.
  public static func goes(from all: [KeychainName], keepingBox: Bool) -> Set<KeychainName> {
    let marks = marksOfClosedBoxes(all)
    return Set(
      all.filter { item in
        if outlasting.contains(where: { $0.covers(item) }) { return false }
        guard item.service == postService else { return true }
        if item.isSynced { return marks.contains(item) }
        return item.account != postDevice || !keepingBox
      })
  }

  /// The same once the server has answered later. By then someone may have set everything up again, so
  /// it's only what was kept for closing. `isUsed` is Friends being here, with the same key.
  public static func goesOnceClosed(from all: [KeychainName], isUsed: Bool) -> Set<KeychainName> {
    marksOfClosedBoxes(all).union(
      all.filter {
        $0.service == postService && !$0.isSynced && $0.account == postDevice && !isUsed
      })
  }

  /// That a box was closed keeps its keys from being used if they turn up again. While there are any
  /// keys, they could be that box's.
  private static func marksOfClosedBoxes(_ all: [KeychainName]) -> Set<KeychainName> {
    let box = all.filter { $0.service == postService && $0.isSynced }
    let hasKeys = box.contains {
      $0.account == "post.box" || $0.account?.hasPrefix("post.keys.") == true
    }
    return hasKeys ? [] : Set(box.filter { $0.account?.hasPrefix("post.off.") == true })
  }

  private func covers(_ item: KeychainName) -> Bool {
    guard item.service == Self.giftService, let account = item.account else { return false }
    return name.covers(account)
  }
}
