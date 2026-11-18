---
name: EpubNest
description: A small, private library and reader for your own EPUBs.
colors:
  paper: "light-dark(#fbf7f1, #1c1713)"
  page: "light-dark(#fffdf9, #251f19)"
  ink: "light-dark(#2a2119, #efe6da)"
  muted: "light-dark(#6d5f52, #b0a190)"
  rule: "light-dark(#ece3d8, #3a3129)"
  edge: "light-dark(#958574, #807061)"
  blank: "light-dark(#f1e6d8, #2e261f)"
  accent: "light-dark(#5e066a, #ae82b4)"
  accent-deep: "light-dark(#4b0555, #bf9bc3)"
  on-accent: "light-dark(#ffffff, #1c1713)"
  danger: "light-dark(#a3261f, #f0897d)"
typography:
  h1:
    fontFamily: "Lora, Georgia, serif"
    fontSize: "2.25rem"
    fontWeight: 600
    lineHeight: 1.11
  h2:
    fontFamily: "Lora, Georgia, serif"
    fontSize: "1.25rem"
    fontWeight: 600
    lineHeight: 1.4
  h3:
    fontFamily: "Lora, Georgia, serif"
    fontSize: "1.125rem"
    fontWeight: 600
    lineHeight: 1.55
  body:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "1rem"
    fontWeight: 400
    lineHeight: 1.5
  book-title:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "0.875rem"
    fontWeight: 600
    lineHeight: 1.375
  meta:
    fontFamily: "Figtree, system-ui, sans-serif"
    fontSize: "0.875rem"
    fontWeight: 400
    lineHeight: 1.43
rounded:
  box: "12px"
  inner: "8px"
  cover: "6px"
spacing:
  grid-gap-x: "20px"
  grid-gap-y: "28px"
  section: "40px"
  gutter-mobile: "16px"
  gutter-desktop: "40px"
components:
  button-primary:
    backgroundColor: "{colors.accent}"
    textColor: "{colors.on-accent}"
    rounded: "{rounded.box}"
    padding: "8px 16px"
    height: "44px"
  button-primary-hover:
    backgroundColor: "{colors.accent-deep}"
  button-secondary:
    backgroundColor: "{colors.page}"
    textColor: "{colors.ink}"
    rounded: "{rounded.box}"
    height: "44px"
  button-quiet:
    textColor: "{colors.accent}"
    rounded: "{rounded.box}"
  button-danger:
    backgroundColor: "{colors.page}"
    textColor: "{colors.danger}"
    rounded: "{rounded.box}"
  input:
    backgroundColor: "{colors.page}"
    textColor: "{colors.ink}"
    rounded: "{rounded.inner}"
    padding: "10px 12px"
  card:
    backgroundColor: "{colors.page}"
    rounded: "{rounded.box}"
    padding: "20px"
  tab-track:
    backgroundColor: "{colors.rule}"
    rounded: "{rounded.box}"
    padding: "4px"
  tab-active:
    backgroundColor: "{colors.page}"
    textColor: "{colors.ink}"
    rounded: "{rounded.inner}"
  cover-blank:
    backgroundColor: "{colors.blank}"
    textColor: "{colors.ink}"
    rounded: "{rounded.cover}"
---

# Design System: EpubNest

## Overview

**Lending desk.** EpubNest should feel like a friendly small library: warm paper, real book covers, and one plum accent. The library leads with what you're reading now (a Continue reading strip of the three most recent books in progress), then every book as a cover grid with a thin progress bar under each cover. Covers and titles are the interface; everything else stays quiet. The reader is calmer and roomier than the library, and the book is the whole screen: no site header.

The direction came from the explore-variants process (Phase 3): five directions, three variations, then a tweaks panel. References are in `design/references/notes.md` (Apple Books, Libby, Oku, iA Writer, Are.na). Bans and decisions are in `design/taste.md`.

Implementation: tokens are Tailwind v4 `@theme` values in `app/assets/tailwind/application.css`; component classes are `@apply` classes in the same file. The live component sheet is `/design-lab/components` (development only).

## Colors

Every color is a `light-dark()` pair. `:root` uses `color-scheme: light dark`, so the OS chooses; any element can force a scheme with its own `color-scheme`. Views never use `dark:` variants.

### Primary
- **accent** (`#5e066a` plum / `#ae82b4` in dark): the one accent. Primary buttons, links, progress fills, the active focus ring, text selection. In dark it is lightened (plum mixed 50% with white) to keep 5:1 contrast on the dark page.
- **accent-deep**: hover for accent surfaces and links.
- **on-accent**: text on accent fills.

### Neutral (warm)
- **paper**: page background. **page**: cards and inputs, one step lighter than paper.
- **ink**: text (never pure black on pure white). **muted**: secondary text (5.8:1 light, 7.1:1 dark on paper).
- **rule**: hairlines, progress tracks, the tab track. Decorative only.
- **edge**: borders that must be seen: inputs and secondary buttons (3.3:1+ in both schemes).
- **blank**: the missing-cover placeholder.

### Reader themes
The reader page takes the reader's theme through `data-theme` on `<html>` (rules at the end of `application.css`), so the toolbar, the surround and Previous / Next follow the book and nothing bright sits around it at night: **light** and **dark** force that side of every token; **sepia** is light with `paper #f1e5cc`, `page #f7eedb`, `ink #3b2c1c` (10.8:1 on paper), `muted #6b563f` (5.6:1), `rule #e3d4b5` and `edge #8f7a5c` (3.3:1); **system** follows the OS. Every other page follows the OS.

### Status
- **danger** (brick red): destructive buttons, form errors, error flashes. A status color, not a second accent: never used for decoration.

### Named Rules
- One accent. Plum marks what you can act on or where you are; it is never a background wash.

## Typography

Two families, both self-hosted (`app/assets/fonts`, Latin subsets) so no request goes to Google:
- **Lora** (serif): headings h1–h3, the wordmark, the title on a missing-cover placeholder.
- **Figtree** (sans): everything else, including book titles and authors on cards.

Base 16px, line height 1.5. Body copy keeps a 65–75ch measure.

### Hierarchy
| Role | Class | Size / line | Weight |
|---|---|---|---|
| h1 (page title) | `text-4xl font-semibold` | 36 / 40 Lora | 600 |
| h2 (section) | `text-xl font-semibold` | 20 / 28 Lora | 600 |
| h3 | `text-lg font-semibold` | 18 / 28 Lora | 600 |
| Body | default | 16 / 24 Figtree | 400 |
| Book title on a card | `text-sm font-semibold` | 14 / 19 Figtree | 600 |
| Meta (author, %, hints) | `.meta` | 14 / 20 Figtree, muted | 400 |
| Caption | `text-xs text-muted` | 12 / 16 | 400 |

Percentages use `tabular-nums`. Headings use `text-balance`.

## Layout

- Page container: `max-w-6xl` (1152px) centred, 16px gutters on a phone, 40px on desktop. Account and form pages use a narrower `max-w-xl` column.
- Library: header, page title with book count and **Add a book**, All / Unread / Read tabs, **Continue reading** (3 cards in a row on desktop, a swipeable strip on a phone), then **All books** as a grid: `minmax(132px, 1fr)` columns on desktop, exactly 3 columns at 390px. Gaps 20px across, 28px down. Sections are 40px apart.
- Fully responsive at 390px and 1440px; no horizontal scroll. Respect the iPhone notch and home bar with `env(safe-area-inset-*)` padding on the outer container.

## Elevation & Depth

Two shadows, warm-tinted in light and darker in dark:
- `shadow-card`: `0 1px 2px` + `0 6px 16px -10px`. Cards, flashes, the Continue reading cards.
- `shadow-lift`: `0 1px 2px`. The active tab.

Cards carry a shadow and no border; inputs and secondary buttons carry a border and no shadow. Never both.

### Motion
Subtle only: 150ms colour transitions with `ease-out` (`--ease-out: cubic-bezier(0.22, 1, 0.36, 1)`) on hover and focus. No entrance or page-turn animation. `prefers-reduced-motion` removes transitions.

## Shapes

- `rounded-box` 12px: cards, buttons, the tab track, flashes, empty states.
- `rounded-inner` 8px: inputs, tabs inside the track, badges.
- `rounded-cover` 6px: book covers and placeholders.
- No pills, except the progress bar's ends.

## Components

### Buttons
`.btn` is the secondary button (page fill, edge border). Add `.btn-primary` (plum fill), `.btn-quiet` (text in plum, no border) or `.btn-danger` (brick text). `.btn-small` for card actions. All are at least 44px tall (36px small with a mouse, 44px under a finger via `pointer-coarse:`; menu items, tabs and header links too), with a visible focus ring and a 50% disabled state. One primary button per screen.

### Cards / Containers
`.card`: page fill, 12px radius, `shadow-card`, 20px padding. Never nested.

### Inputs / Fields
`.label` above `.input` (also used for `<select>` and file inputs). Edge border, plum border on focus, danger border when `aria-invalid` or inside `.field_with_errors`. Errors appear as a danger-tinted list from `shared/_errors`, or a line of `text-danger` under the field. Checkboxes take the accent color.

### Navigation
Header: the Lora wordmark in plum on the left, `.nav-link` items on the right (`.nav-link-active` for the current page). Filters are a segmented control: `.tabs` track holding `.tab` / `.tab-active`.

### Messages
`.flash` (notice, `role="status"`) and `.flash .flash-alert` (`role="alert"`, danger tint).

### Empty, loading and error states
`.empty` holds a short sentence and, where there is one, the one action ("No books yet." + Add a book). Loading shows blank cover shapes in `bg-blank`, without animation. Errors say what failed and offer Try again.

### Book card (signature component)
- **In the grid:** cover (`.cover`, 2:3), then a `.progress` bar, the title (two lines, `text-sm font-semibold`) and the author (`.meta`, one line). Read books are dimmed to 60% and get a "Read" `.badge`, except in the Read tab, which already says so. The progress bar is decorative (`aria-hidden`); screen readers get "42% read" once. Two books with the same title get an "Added 12 November 2026" line. The Options button shows on hover or focus with a mouse and always under a finger, with a 44px hit area. The whole card opens the reader.
- **Continue reading card:** `.card` with an 80px cover, title, author, progress bar, "42% read" ("Just started" at 0%), and a plum **Continue** link.
- **Missing cover:** `.cover .cover-blank`, a `bg-blank` block with the title in Lora and the author set at the bottom, clear of the Options button.

### Reader (signature component)
One quiet toolbar row: a quiet "Library" back link, the Chapters select, icon buttons for Bookmark this page (filled when the page is marked) and the Bookmarks menu, and **Aa** for Font, Size, Layout and Theme. The book is capped at `max-w-2xl` (65–75 characters a line at 100%) and fills the height of the screen (`100dvh` minus the toolbar and Previous / Next); from `sm` up it sits in a `.card`, on a phone straight on the page, edge to edge. Paragraphs get a 1.6 line height. While it opens the book's place shows "Opening *Title*…"; a failure, or 20 s without opening, shows the problem with Try again / Back to library. Previous / Next are quiet buttons with chevrons under the book; between them the position ("Chapter III · 34%") or a reader message for 5 s (8 s with an Undo). Menus close on an outside click or Escape.

## Do's and Don'ts

### Do:
- Use the tokens and component classes; write one-off layout as Tailwind utilities in the view.
- Keep one primary action per screen and plain, specific labels ("Add a book", "Continue").
- Show progress on every book.
- Check 390px and 1440px, light and dark, before calling a screen done.

### Don't:
- Hardcode a hex value, font or radius in a view.
- Use plum or danger as a background wash, or add a second accent.
- Put a border and a shadow on the same element, or nest cards.
- Use gradients, glass effects, pills, emoji as icons, or eyebrow labels above headings.
- Animate anything beyond a 150ms colour fade.
