# The website

Dusk's website is `site/`: plain HTML and CSS, with no build step, no framework, no script and nothing from another origin. It is served by Cloudflare Pages. The domain is expected to be `dusk.alders.dev` but isn't final; nothing else in the repo names it, and the pages link to each other by path only.

## Pages

| Path | File | What it is |
|---|---|---|
| `/` | `site/index.html` | The product page. Its words come from `docs/app-store.md`'s listing |
| `/privacy/` | `site/privacy/index.html` | `docs/privacy.md`, word for word |
| `/support/` | `site/support/index.html` | The support address, and short answers on Screen Time, location, Health, the pause, the free nights, restoring and deleting |
| any other | `site/404.html` | Cloudflare Pages serves it for a path that doesn't exist |

`site/_headers` sets the security headers on every response (a CSP with no script and nothing but the site itself, `Referrer-Policy: no-referrer`, `X-Content-Type-Options`, `Permissions-Policy`, framing refused) and a year's cache on `site/img/`. `site/robots.txt` allows everything.

## Rules
- **Nothing third party:** no analytics, cookies, web fonts, CDNs, embeds or scripts. The CSP refuses them anyway. System fonts only.
- **The privacy page follows `docs/privacy.md`.** Whenever `docs/privacy.md` changes, `site/privacy/index.html` changes in the same pull request, with the same words and date.
- **The product page follows the app.** Its claims are no stronger than what the app does, in the app's voice (spec §8). When `docs/app-store.md`'s listing or a number in `TollConfig` changes, check the page and the support answers.
- **Screenshots** are real renders (`docs/renders.md`) in `site/img/`, one dark and one light per screen, shown by `<picture>` and `prefers-color-scheme`. They are WebP at the renders' 600 px width. Images are cached for a year, so a changed image gets a new file name.
- **Colours** are the app's tokens (`ios/Packages/TollUI/Sources/TollUI/Tokens/`): dark first, light as warm paper, nothing pure white (decisions D95). The sky is Your sky's evening light in both schemes.
- Check a change at 320, 390 and 1440 px wide, in light and dark, and that no request leaves the origin.

## Setting it up on Cloudflare Pages
1. Cloudflare dashboard › Workers & Pages › Create › Pages › Connect to Git. Pick `adit-rah/toll`.
2. Settings:
   - Production branch: `main`
   - Framework preset: None
   - Build command: empty
   - Build output directory: `site`
   - Root directory: empty (the repo root)
3. Save and deploy. Each push to `main` deploys the site; other branches get preview URLs. To keep previews off, set Settings › Builds & deployments › Preview branches to None.

## The domain
1. In the Pages project: Custom domains › Set up a custom domain, and enter the domain (for now, `dusk.alders.dev`).
2. If `alders.dev` is on Cloudflare DNS, Cloudflare adds the CNAME itself. If not, add a CNAME from the subdomain to the project's `<project>.pages.dev` at the DNS host, and wait for Cloudflare to mark the domain Active.
3. Check `https://<domain>/`, `/privacy/` and `/support/` open, and that a made-up path shows the 404 page.

## After the domain works
- **The app.** In `ios/Config/Base.xcconfig`, set `TOLL_PRIVACY_URL` to `https://<domain>/privacy/` and `TOLL_SUPPORT_EMAIL` to the support address. Settings › Privacy and Contact appear in the app only once these are set.
- **The support address.** Replace `SUPPORT_EMAIL_HERE` in `site/support/index.html` (it is the only place) with the same address.
- **App Store Connect.** Support URL: `https://<domain>/support/`. Privacy Policy URL: `https://<domain>/privacy/`. Marketing URL, if wanted: `https://<domain>/`.
- **The App Store link.** Once Dusk is on the App Store, the home page's hero button can point at its listing instead of "How it works". It is a plain link: no badge script.
