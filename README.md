# Tests of `Widgets`

Failed. It didn't get as far as the end of the tests.

Commit `8d15f9f` · Xcode 27.2 · on macOS · 13 s · job 20261225T234340Z-3c9973ce

```
error: SwiftCompile normal arm64 failed with a nonzero exit code. Command line:     cd ios/Packages
    
ios/Packages/Windows/Sources/WindowDrawing/WindowView.swift:91:45: error: 'Picture' is ambiguous for type lookup in this context
 89 |     }
 90 | 
 91 |     private func picture(_ size: CGSize) -> Picture {
    |                                             `- error: 'Picture' is ambiguous for type lookup in this context
 92 |       guard let words else {
 93 |         return WindowEngine().friend(

WindowEngine.Picture:1:15: note: found this candidate
 1 | public struct Picture : Sendable {
   |               `- note: found this candidate
 2 |     public var below: [WindowEngine.Element]
 3 |     public var living: WindowEngine.Living?

(elsewhere):187:8: note: found this candidate
185 | };
186 | 
187 | struct Picture {
    |        `- note: found this candidate
188 |   short               picSize;
189 |   Rect                picFrame;

ios/Packages/Windows/Sources/WindowDrawing/WindowView.swift:103:18: error: 'Picture' is ambiguous for type lookup in this context
101 | 
102 |   struct PictureView: View {
103 |     let picture: Picture
    |                  `- error: 'Picture' is ambiguous for type lookup in this context
104 |     let now: Date
105 |     let runs: Bool

WindowEngine.Picture:1:15: note: found this candidate
 1 | public struct Picture : Sendable {
   |               `- note: found this candidate
 2 |     public var below: [WindowEngine.Element]
 3 |     public var living: WindowEngine.Living?

(elsewhere):187:8: note: found this candidate
185 | };
186 | 
187 | struct Picture {
    |        `- note: found this candidate
188 |   short               picSize;
189 |   Rect                picFrame;
error: Build failed
error: fatalError

```
