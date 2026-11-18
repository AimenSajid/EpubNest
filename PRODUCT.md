# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users
Anyone who signs up. Once it's hosted, EpubNest is a public reading app, and each account is a private library of the reader's own EPUBs. Readers use it just as much on a phone (in bed, on a commute, in iPhone Safari) as on a laptop at a desk, so both are first-class.

## Product Purpose
Read your own EPUBs in the browser, on any device, and pick up where you stopped. Upload a book and its title, author and cover are read from the file. Open it from the library and the reader returns to your saved place. It works if the reader forgets about the app and just reads.

## Positioning
A deliberately small, private reader for books you already own. It has no store, no social features, no tags, search or shelves: just a library, a reader, progress and bookmarks, done well rather than many features done halfway.

## Operating Context
- The library (`/`): cards with a cover, title, author and progress, filtered by All / Unread / Read. A card opens the reader.
- The reader: Previous / Next, arrow keys, a Chapters menu, Bookmarks with notes, and settings for font (serif / sans / mono), size (80–200%), Paged / Scroll and System / Light / Dark, all saved to the account.
- Account: name, email, change password (signs out every other browser), delete account.
- Signed-out visitors to `/` see a welcome page with Sign in / Sign up.
- Sessions can be long. Dark mode and phone ergonomics (notch, home bar) matter.

## Capabilities and Constraints
- Rails 8.1, Hotwire, Tailwind v4, importmap with no Node build. epub.js renders books in a sandboxed iframe.
- EPUB only, up to 50 MB. A cover is taken from the EPUB when it has one; otherwise there's a placeholder.
- No password reset, no API, no offline reading (on hold), and it isn't installable as a PWA (dropped).
- Planned: read aloud with the Web Speech API, and hosting on an Oracle Cloud VM.

## Brand Commitments
- Name: EpubNest. `public/icon.svg` / `icon.png` are the existing icons.
- Voice: plain, short, friendly sentences ("Your password was changed.", "Bookmark added.").

## Evidence on Hand
No testimonials, user numbers, reviews or press. Don't make any up. Sample books come from Project Gutenberg.

## Product Principles
1. **Stay small.** Add only what makes reading itself better. Tags, search and shelves stay out.
2. **The book comes first.** In the reader, the app's controls step back and the text leads.
3. **Privacy is visible.** Readers should feel their library is theirs alone, and the app never hints that other users' records exist.
4. **Accessible reading.** Keyboard use, adjustable text and readable contrast are core features, not extras.

## Accessibility & Inclusion
WCAG 2.2 AA. Everything works by keyboard, including turning pages and the reader's menus. The reader's text size and font are adjustable, and both light and dark modes meet contrast requirements.
