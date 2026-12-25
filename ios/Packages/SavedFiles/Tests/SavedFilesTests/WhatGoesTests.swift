import Testing

@testable import SavedFiles

struct WhatGoesTests {
  private func post(_ account: String, isSynced: Bool = true) -> KeychainName {
    KeychainName(service: "post", account: account, isSynced: isSynced)
  }
  private var here: [KeychainName] {
    ["post.device", "post.outbox", "post.inbox"].map { post($0, isSynced: false) }
  }
  /// What the iPhone that holds the box can't do without.
  private var box: [KeychainName] {
    [
      "post.box", "post.keys.1", "post.off.0", "post.closing.a.0", "post.friend.1.a",
      "post.link.1.b", "post.removed.1.c",
    ].map { post($0) }
  }
  private let gift = KeychainName(
    service: Saved.giftService, account: "window-gift.hills", isSynced: true)
  private let others = [
    KeychainName(service: "saved", account: "phone.mark", isSynced: false),
    KeychainName(service: "com.advan.toll", account: "nights.2026", isSynced: true),
    // Nobody's, or with a gift's name and not in its place.
    KeychainName(service: nil, account: nil, isSynced: true),
    KeychainName(service: "saved", account: "window-gift.hills", isSynced: true),
    KeychainName(service: Saved.giftService, account: "else", isSynced: true),
  ]

  @Test func whatTheBoxHasInICloudIsNeverTakenFromHere() {
    let all = here + box + [gift] + others
    #expect(Saved.goes(from: all, keepingBox: false) == Set(here + others))
    #expect(Saved.goes(from: all, keepingBox: true) == Set(here.dropFirst() + others))
    #expect(Saved.goesOnceClosed(from: all, isUsed: true).isEmpty)
    #expect(Saved.goesOnceClosed(from: all, isUsed: false) == Set(here.prefix(1)))
  }

  /// iCloud brings the items in any order, so a friend can be here before the keys are.
  @Test func whatCameBeforeItsKeysStays() {
    let early = [post("post.friend.1.a"), post("post.removed.1.c"), post("post.closing.a.1")]
    #expect(Saved.goes(from: early, keepingBox: false).isEmpty)
    #expect(Saved.goes(from: early + [post("post.newer")], keepingBox: false).isEmpty)
  }

  @Test func theMarkOfAClosedBoxGoesOnceNoKeysAreLeft() {
    let mark = post("post.off.0")
    #expect(Saved.goes(from: [mark, gift], keepingBox: false) == [mark])
    #expect(Saved.goesOnceClosed(from: [mark, gift] + others, isUsed: true) == [mark])
    for keys in ["post.box", "post.keys.0", "post.keys.1"] {
      #expect(Saved.goes(from: [mark, post(keys)], keepingBox: false).isEmpty, "\(keys)")
      #expect(Saved.goesOnceClosed(from: [mark, post(keys)], isUsed: false).isEmpty, "\(keys)")
    }
  }

  /// The real names on the list, each in its place.
  @Test func everythingElseOnTheListGoes() {
    let names = Saved.all.filter { $0.place == .keychain || $0.place == .iCloudKeychain }
      .filter { !Saved.friends.contains($0) && $0.outlasts == nil }
      .map {
        KeychainName(
          service: "any", account: ($0.name.text ?? "") + "x", isSynced: $0.place.travels)
      }
    #expect(!names.isEmpty && Saved.goes(from: names, keepingBox: true) == Set(names))
  }
}
