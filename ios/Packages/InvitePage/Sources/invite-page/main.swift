import Foundation
import InvitePage
import Look

// invite-page <folder> <where the app is got> <TeamID.bundle.id>
let given = Array(CommandLine.arguments.dropFirst())
guard given.count == 3, let store = URL(string: given[1]), store.scheme == "https",
  let font = FontFile.url, let license = FontFile.license
else {
  print("Say: invite-page <folder> <https address to get the app> <TeamID.bundle.id>")
  exit(64)
}

let folder = URL(fileURLWithPath: given[0], isDirectory: true)
let files = Site(store: store, app: given[2]).files()
for (path, text) in files {
  let file = folder.appendingPathComponent(path)
  try FileManager.default.createDirectory(
    at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
  try Data(text.utf8).write(to: file)
}
for (source, path) in [(font, "Figtree.ttf"), (license, "OFL.txt")] {
  try Data(contentsOf: source).write(to: folder.appendingPathComponent(path))
}
print("\(files.count + 2) files in \(folder.path)")
