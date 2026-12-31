# Compile

The build failed. Commit `55f5df8` · Xcode 27.2 · iOS simulator, Debug · job 20261231T225104Z-67167600

2 errors:

```
ios/Packages/Stage/Sources/Stage/Transitions.swift:74:16: error: main actor-isolated static property 'still' can not be referenced from a nonisolated context
 57 |   extension AnyTransition {
 58 |     /// For the pages a finger moves. The same kind as the others.
 59 |     @MainActor static var still: AnyTransition {
    |                           `- note: static property declared here
 60 |       Movement.iPhonesOwn.motion(MoveSettings()).transition(goes: 0)
 61 |     }

ios/Packages/Stage/Sources/Stage/Transitions.swift:79:26: error: main actor-isolated static property 'still' can not be referenced from a nonisolated context
 57 |   extension AnyTransition {
 58 |     /// For the pages a finger moves. The same kind as the others.
 59 |     @MainActor static var still: AnyTransition {
    |                           `- note: static property declared here
 60 |       Movement.iPhonesOwn.motion(MoveSettings()).transition(goes: 0)
 61 |     }
```
