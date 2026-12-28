# Tests of `Start`, filter `UpdatedAppTests`

Failed. It didn't get as far as the end of the tests.

Commit `122ff12` · Xcode 27.2 · on macOS · 88 s · job 20261228T194309Z-41a40c60

```
warning: 'swift-asn1': skipping cache due to an error: Failed to clone repository https://github.com/apple/swift-asn1.git:
    Cloning into bare repository '(elsewhere)'...
    fatal: unable to access 'https://github.com/apple/swift-asn1.git/': Failed to connect to github.com port 443 after 3 ms: Couldn't connect to server
warning: 'swift-crypto': skipping cache due to an error: Failed to clone repository https://github.com/apple/swift-crypto.git:
    Cloning into bare repository '(elsewhere)'...
    fatal: unable to access 'https://github.com/apple/swift-crypto.git/': Failed to connect to github.com port 443 after 3 ms: Couldn't connect to server
warning: 'start': ignoring duplicate product 'FriendsDevice' from package 'friends'
warning: 'start': found 161 file(s) which are unhandled; explicitly declare them as resources or exclude from the target
    ios/Packages/Start/Tests/KeptTests/Samples/alarm.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/alarm.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/all-nights.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/all-nights.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/bad-night.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/bad-night.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/calendar.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/calendar.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/choices.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/choices.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/choices.json/2.json
    ios/Packages/Start/Tests/KeptTests/Samples/choices.json/2.txt
    ios/Packages/Start/Tests/KeptTests/Samples/day.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/day.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/erasing-ready.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/erasing-ready.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/erasing.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/erasing.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/evening.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/evening.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/evening.json/2.json
    ios/Packages/Start/Tests/KeptTests/Samples/evening.json/2.txt
    ios/Packages/Start/Tests/KeptTests/Samples/friends.json/1.json
    ios/Packages/Start/Tests/KeptTests/Samples/friends.json/1.txt
    ios/Packages/Start/Tests/KeptTests/Samples/friends.json/2.json
ios/Packages/Start/Package.swift: StartTests-product: clang: error: linker command failed with exit code 1 (use -v to see invocation)
error: Ld build/tests/Start/out/Products/Debug/StartTests.xctest/Contents/MacOS/StartTests normal failed with a nonzero exit code. Command line:     cd ios/Packages/Start
    (elsewhere) -Xlinker -reproducible -target arm64-apple-macos15.0 -Xlinker -bundle -sdk (elsewhere) -Xlinker -no_warn_duplicate_libraries -Lbuild/tests/Start/out/Intermediates.noindex/EagerLinkingTBDs/Debug -Lbuild/tests/Start/out/Products/Debug -L/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/usr/lib -Fbuild/tests/Start/out/Intermediates.noindex/EagerLinkingTBDs
error: Build failed
error: fatalError

```
