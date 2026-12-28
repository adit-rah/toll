import Foundation
import Friends
import Promises
import SavedFiles

/// The friends list in its file. Out of every backup, since the names in it are for this iPhone alone.
public struct FriendsFile: CircleStore {
  private let store: any Storing<Friends.Circle>

  public init?(kept: URL, files: any Filing) {
    guard let store = files.open(.friendsList, in: kept, format: .friendsList) else { return nil }
    self.store = store
  }

  public init?(kept: URL, disk: any Disk = PhoneDisk()) {
    self.init(kept: kept, files: PlainFiles(disk))
  }

  public func read() -> StoredCircle {
    switch store.read() {
    case .nothing: .nothing
    case .value(let circle): .circle(circle)
    case .shut, .newer: .shut
    // `Circle` reads part of itself, and knows what that changes. From here nobody would.
    case .part, .unreadable: .broken
    }
  }

  public func write(_ circle: Friends.Circle) -> Bool { store.write(circle) == .saved }
}

extension Format where Value == Friends.Circle {
  /// 2: a gift says when it's sent again. An earlier one never says so, and reads as its first time.
  /// 3: an answer to a link says which night it last went, no longer when it may first go. An earlier
  /// one reads as not sent, so it goes with the next thing sent to them.
  public static var friendsList: Self { Format(schema: 3, steps: [1: { $0 }, 2: { $0 }]) }
}

extension WritePass {
  /// 32 bytes from the system's own source, which nobody can guess.
  public static func new() -> WritePass {
    var system = SystemRandomNumberGenerator()
    let bytes = Data((0..<32).map { _ in UInt8.random(in: .min ... .max, using: &system) })
    let text = bytes.base64EncodedString()
      .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
      .replacingOccurrences(of: "=", with: "")
    return WritePass(secret: text)
  }
}

extension FriendsDesk {
  /// The friends part as the app runs it. Nil when its list has no folder.
  public static func onPhone(kept: URL, files: any Filing, letters: any LettersPart) -> FriendsDesk?
  {
    FriendsFile(kept: kept, files: files).map {
      FriendsDesk(
        store: $0, letters: letters, shelf: FriendsWidgetFile(kept: kept, files: files),
        calendar: { .autoupdatingCurrent }, newPass: WritePass.new, patience: .seconds(1))
    }
  }
}
