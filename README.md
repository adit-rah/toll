# Tests of `Start`, filter `WithFriendsTests`

Failed. It didn't get as far as the end of the tests.

Commit `6200ceb` · Xcode 27.2 · on macOS · 65 s · job 20261226T002508Z-9fbece59

```
error: SwiftCompile normal arm64 ios/Packages/Start/Tests/WithFriendsTests/DeletingFriendsTests.swift failed with a nonzero exit code. Command line:     cd ios/Packages
    builtin-SwiftPerFileCompile DeletingFriendsTests.swift
macro expansion #expect:1:60: error: property access can throw but is not marked with 'try'
`- ios/Packages/Start/Tests/WithFriendsTests/DeletingFriendsTests.swift:24:67: note: expanded code originates here
22 |     let two = try await TwoFriends()
23 |     let sam = try two.samAtAdas
24 |     #expect(await two.sam.send(.send(.bigDay, to: two.adaAtSams)))
   |     |- note: in expansion of macro 'expect' here
   |     |- note: in expansion of macro 'expect' here
   |     |- note: in expansion of macro 'expect' here
   |     `- note: in expansion of macro 'expect' here
   +--- macro expansion #expect ----------------------------------------
   |1 | Testing.__checkValue(await two.sam.send(.send(.bigDay, to: two.adaAtSams)),expression: .__fromSyntaxNode("await two.sam.send(.send(.bigDay, to: two.adaAtSams))"),comments: [],isRequired: false,sourceLocation: Testing.SourceLocation.__here()).__expected()
   |  |                                                            |- error: property access can throw but is not marked with 'try'
   |  |                                                            |- note: did you mean to use 'try'?
   |  |                                                            |- note: did you mean to handle error as optional value?
   |  |                                                            `- note: did you mean to disable error propagation?
   +--------------------------------------------------------------------
25 |     two.office.hold(["/collect", "/leave"])
26 |     let old = try #require(two.ada.host.started.friends?.friends)
error: Build failed
error: fatalError

```
