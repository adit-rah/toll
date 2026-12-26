import Foundation

/// The first lines of what iPhone keeps about a crash: which piece of the program, and where in it.
/// Everything else it has is left unread.
public enum CrashFrames {
  static let most = 6

  private struct Tree: Decodable { var callStacks: [Stack] }
  private struct Stack: Decodable {
    /// The one that crashed.
    var threadAttributed: Bool?
    var callStackRootFrames: [Frame]
  }
  private struct Frame: Decodable {
    var binaryName: String?
    var offsetIntoBinaryTextSegment: Int?
    var subFrames: [Frame]?
  }

  /// `tree` is Apple's, as JSON. Nothing when it isn't shaped as expected.
  public static func top(of tree: Data) -> [String] {
    guard let tree = try? JSONDecoder().decode(Tree.self, from: tree),
      let stack = tree.callStacks.first(where: { $0.threadAttributed == true })
        ?? tree.callStacks.first
    else { return [] }
    var lines: [String] = []
    var next = stack.callStackRootFrames.first
    while let frame = next, lines.count < most {
      if let name = frame.binaryName, let place = frame.offsetIntoBinaryTextSegment {
        lines.append("\(name) + \(place)")
      }
      next = frame.subFrames?.first
    }
    return lines
  }
}
