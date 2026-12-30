# The invitation page

The app loads none of this package. It waits for a server: the post office needs an address.

What someone without the app sees when they tap an invitation. It is plain files: a page for each look
a link can name (`/<window>/<shape>/<frame>`), a style sheet, the font, and the two files a host and
iPhone read. No script. The part of the link after `#` never reaches the server, and nothing on the
page reads it. **It isn't put anywhere.**

```sh
swift test
INVITE_PAGE_OUT=<folder> INVITE_PAGE_STORE=<https address to get the app> \
  INVITE_PAGE_APP=<TeamID.bundle.id> swift test --filter writeThePage
```

The host has to serve `a/b/c.html` at `/a/b/c`, `404.html` for anything else, and the headers in
`_headers`. Cloudflare's static assets do all three.

The page can't hand the link to the app, so someone who has the app taps the link in their message
again. That works only once the app is set up for the page's domain.
