# Renders

The build failed. Commit `427a78f` · Xcode 27.2 · iOS simulator, Debug · job 20261228T211712Z-b5db41c2

1 errors:

```
ios/Packages/Stage/Sources/Stage/Rows.swift:144:32: error: missing argument for parameter 'apps' in call
142 |       case .apps(let shown, let more):
143 |         HStack(spacing: 4) {
144 |           AppIcons(shown: shown, context: context)
    |                                `- error: missing argument for parameter 'apps' in call
145 |           if let more { Say(more, .small) }
146 |         }
```
