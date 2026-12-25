/** The length of every sealed note. */
export const noteLength = 1024;
/** A note is gone after this long at most. */
export const noteLife = 48 * 3600;
/** The moment a note ends is rounded down to this, so it doesn't say when the note came. */
export const noteLifeStep = 6 * 3600;
/** Notes one write pass may leave in one box in a day. */
export const notesADay = 30;
/** Notes handed over at once, and hashes taken back: what a request and a D1 statement have room for. */
export const notesAtOnce = 90;
/** Weeks without the owner coming by before a box is erased: at least 90 days. */
export const weeksUnopened = 14;
/** Twenty friends, and as many invitations waiting. */
export const mostPasses = 40;
/** How far a phone's clock may be from the server's on a signed call. */
export const clockSlack = 300;
export const largestRequest = 8192;
