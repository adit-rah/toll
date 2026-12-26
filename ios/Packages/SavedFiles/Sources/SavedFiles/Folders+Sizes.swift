import Foundation
import Promises

extension Folders {
  /// How big each file on the one list is now, by its name there. Nothing is opened, and a file that's
  /// on no list isn't named.
  public func sizes() -> [(name: SavedFile.ID, bytes: Int)] {
    Saved.all.filter { $0.place.isFile && $0.age == .now }.compactMap { saved in
      guard case .exact(let name) = saved.name, let folder = folder(for: saved.place),
        let about = try? FileManager.default.attributesOfItem(
          atPath: folder.appendingPathComponent(name).path),
        let bytes = about[.size] as? Int
      else { return nil }
      return (saved.file.id, bytes)
    }
  }
}
