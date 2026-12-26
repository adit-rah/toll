# Tests of `Shop`, filter `ProbeTests`

Failed. Tests failed.

Commit `11bd252` · Xcode 27.2 · on macOS · 10 s · job 20261226T000342Z-19b8e518

```
✘ Test theTestStoreSellsOutsideAnApp() recorded an issue at ProbeTests.swift:19:7: Expectation failed: prices.count == 13
↳ [:]
↳ prices.count == 13 → false
↳   prices.count → 0
✘ Test theTestStoreSellsOutsideAnApp() recorded an issue at ProbeTests.swift:21:7: Expectation failed: bought != .failed
↳ .failed
↳ bought != .failed → false
↳   bought → .failed
✘ Test theTestStoreSellsOutsideAnApp() recorded an issue at ProbeTests.swift:23:7: Expectation failed: !says.owned.isEmpty
↳ AppleSays(owned: [], refunded: [], unsent: [])
↳ !says.owned.isEmpty → true
↳   says.owned.isEmpty → false
↳     says.owned → []
↳     isEmpty → true
✘ Test theTestStoreSellsOutsideAnApp() failed after 0.069 seconds with 3 issues.
✘ Suite ProbeTests failed after 0.070 seconds with 3 issues.
✘ Test run with 1 test in 1 suite failed after 0.070 seconds with 3 issues.
Note: Some test targets reported failures:
  - ShopStoreTests (Swift Testing)

```
