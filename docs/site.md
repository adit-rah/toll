# The website

Dusk's website (home, privacy and support) lives in its own private repo and is deployed by Cloudflare Pages from there, so the site's deploy isn't tied to this public repo (decisions D120). Its README has the pages, the rules and the Cloudflare settings. It is at https://dusk.alders.dev, and the support address is dusk@alders.dev.

What this repo still owns:
- **`docs/privacy.md` is the privacy page's source.** When it changes, the website's privacy page changes to the same words and date.
- **`docs/app-store.md` and the app's copy are the site's words.** When the listing or a number in `TollConfig` changes, the site's home and support pages are checked.
- **The app's links.** `TOLL_PRIVACY_URL` in `ios/Config/Base.xcconfig` is `https://dusk.alders.dev/privacy/` and `TOLL_SUPPORT_EMAIL` is `dusk@alders.dev`; Settings shows Privacy and Contact because they are set. App Store Connect takes `https://dusk.alders.dev/support/` and `https://dusk.alders.dev/privacy/`.
