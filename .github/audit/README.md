# Accessibility audit

Apple's audit of every made-up scene on the smallest iPhone, at the usual and the largest text. Run by hand: the `access-audit` workflow. It reads only what's on screen, not what's below a scroll.

False alarms, so nobody chases them again:
- "Dynamic Type unsupported" on pages with a time picker: Apple's own wheel.
- "Contrast failed" where text sits in the fade at the edge of a scroll, or on a disabled button or a placeholder.
- "Goodnight." not human-readable: it's the word.
- "Contrast nearly passed" and clipped type on the developer pages (`new-list`, `new-lock`, `new-type`, `new-parts…`).
