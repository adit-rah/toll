# Tests of `Start`, filter `OwnerTests HeldSetupTests`

Failed. It didn't get as far as the end of the tests.

Commit `967e02b` · Xcode 27.2 · on macOS · 10 s · job 20261226T091633Z-ae31fc77

```
ios/Packages/Start/Package.swift: StartTests-product: clang: error: linker command failed with exit code 1 (use -v to see invocation)
error: Ld build/tests/Start/out/Products/Debug/StartTests.xctest/Contents/MacOS/StartTests normal failed with a nonzero exit code. Command line:     cd ios/Packages/Start
    (elsewhere) -Xlinker -reproducible -target arm64-apple-macos15.0 -Xlinker -bundle -sdk (elsewhere) -Xlinker -no_warn_duplicate_libraries -Lbuild/tests/Start/out/Intermediates.noindex/EagerLinkingTBDs/Debug -Lbuild/tests/Start/out/Products/Debug -L/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/usr/lib -Fbuild/tests/Start/out/Intermediates.noindex/EagerLinkingTBDs
error: Build failed
error: fatalError

```
