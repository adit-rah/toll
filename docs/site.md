# The website

Dusk's website (home, privacy and support) lives in its own private repo and is deployed by Cloudflare Pages from there, so the site's deploy isn't tied to this public repo (decisions D120). Its README has the pages, the rules and the Cloudflare settings.

What this repo still owns:
- **`docs/privacy.md` is the privacy page's source.** When it changes, the website's privacy page changes to the same words and date.
- **`docs/app-store.md` and the app's copy are the site's words.** When the listing or a number in `TollConfig` changes, the site's home and support pages are checked.
- **The app's links.** Once the domain works, `TOLL_PRIVACY_URL` in `ios/Config/Base.xcconfig` is set to `https://<domain>/privacy/` and `TOLL_SUPPORT_EMAIL` to the support address; Settings shows Privacy and Contact only once these are set. App Store Connect takes `https://<domain>/support/` and `https://<domain>/privacy/`.
