/** The length of every sealed note. */
export const noteLength = 1024;
/** A note is gone after this long at most. */
export const noteLife = 48 * 3600;
/** The moment a note ends is rounded down to this, so it doesn't say when the note came. */
export const noteLifeStep = 6 * 3600;
/** A held note waits this long to be collected: a take down has to reach a phone that's been away. */
export const heldLife = 30 * 86400;
/** Notes one write pass may leave in one box in any hour, and in any day. A gift is up to 12. */
export const notesAnHour = 12;
export const notesADay = 20;
/** Notes handed over at once, and hashes taken back: what a request and a D1 statement have room for. */
export const notesAtOnce = 90;
/** Weeks without the owner coming by before a box is erased: at least 90 days. */
export const weeksUnopened = 14;
/** Weeks a closed box and a box's cancelled passes are remembered after it has gone: over 400 days. */
export const weeksRemembered = 58;
/** Cancelled passes kept for a box, and how many one call can name. */
export const mostCancelled = 500;
export const cancelledAtOnce = 90;
/** Days a link is good for, with one to spare, and how many cancelled links' passes a box keeps. */
export const mostLinkDays = 8;
export const mostLinks = 100;
/** Days a box with no pass is kept: nobody can write to it. */
export const daysWithoutPass = 7;
/** New boxes from one network address in an hour, and in all. Boxes already open aren't counted out. */
export const newBoxesAnHour = 10;
export const mostBoxes = 200_000;
/** Boxes the sweep erases in one transaction. */
export const sweptAtOnce = 500;
/** Twenty friends, and as many invitations waiting. */
export const mostPasses = 40;
/** How far a phone's clock may be from the server's on a signed call. */
export const clockSlack = 300;
export const largestRequest = 8192;
/**
 * Calls taken in one UTC day, from everyone together. Past it each is refused before anything else is
 * read or written: about 3 million a month, inside what the paid plan includes. `MOST_CALLS` overrides.
 */
export const mostCallsADay = 100_000;
/** Days the daily counts are kept. */
export const daysCounted = 35;

/** 18:00 UTC, when everybody's held notes are given out. */
export const dailyMoment = 18 * 3600;

export const pushesAMinute = 500;
