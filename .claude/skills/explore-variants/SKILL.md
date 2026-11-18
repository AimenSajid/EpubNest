---
name: explore-variants
description: Use when starting the visual design of a project or a key screen, or when redesigning one. It collects references, shows several design directions side by side, adds a live tweaks panel, then locks the chosen design into tokens, DESIGN.md and a component sheet.
---

# Explore variants

Take one screen from "no design" to a locked design system in five steps, with the user choosing at every step.

## Always

- Follow `DESIGN.md`, `design/taste.md` and Impeccable's rules (when installed). Project specifics live there, not here. If the taste file is missing, ask for its bans and decisions before starting.
- Work on **one screen at a time**. Name it before starting.
- Use **realistic seed data**: real-looking names and content, one very long item that wraps, a missing image, an empty state and a large list. Add a development-only seed task if the project lacks one.
- Design pages are **development-only**: routes wrapped in a development check (Rails: `if Rails.env.development?`), never linked from the real UI.
- Every color, font, size, space, radius and shadow on a design page is a CSS custom property, so steps 4 and 5 can reuse it.
- Screenshot at **1440px** and **390px** after building anything, check against the taste file's bans and Impeccable's anti-patterns, and fix before showing the user.
- Stop at every **CHECKPOINT** and wait. Keep rounds small: no extra variants beyond the counts below.

## Screenshots

Use whatever browser tool is available (a browser MCP, Playwright, or headless Chrome: `chrome --headless --no-sandbox --window-size=1440,900 --screenshot=out.png URL`). Wait for the page to finish loading, dismiss cookie banners where possible, and take a full-page shot when the screen scrolls. Pages behind a login can't be captured: say so and suggest a public page instead. Look at every screenshot before showing it.

## Step 1: Collect references

1. **Input:** URLs from the user, or a description of the feel they want.
2. **From a description:** suggest 6–8 real, well-known products with that look. Screenshot each (desktop and mobile) onto one development-only comparison page, labelled with the product name and one line on why it fits.
3. **Save at most 5** chosen references to `design/references/` (`<name>-desktop.png`, `<name>-mobile.png`).
4. Write `design/references/notes.md`, one line per reference:
   `- **Name** (url): take: what to borrow. ignore: what not to copy (brand colors, logos, exact layout).`
5. Add the chosen names to "Products whose look I like" in `design/taste.md`.

**CHECKPOINT:** the user picks or confirms the references.

## Step 2: Directions

1. Build **4–5 clearly different directions** of the one screen, side by side on a single development-only page (e.g. `/design-lab`). Each is scoped by its own wrapper class so their styles don't leak.
2. Define each direction by four things, shown as its label:
   - **aesthetic:** a named style family (e.g. "Swiss editorial", "warm bookshop", "quiet utility")
   - **reference:** which saved reference it draws on
   - **intent:** who uses this screen and what they need to do here
   - **guardrails:** the taste file's bans it must respect
3. Translate, don't copy: borrow composition, typography and restraint; use this project's own content and voice.
4. Directions must differ in structure (layout, type, density, imagery), not just color.
5. Screenshot each, check it against the banned list, fix, then show.

**CHECKPOINT:** the user picks one direction.

## Step 3: Narrow down

1. Replace the comparison page with **2–3 variations** of the chosen direction.
2. They differ in layout, density or type treatment, not just color. Label each with what changed.
3. Screenshot, check, fix, show.

**CHECKPOINT:** the user picks one variation.

## Step 4: Tweaks panel

Add a small floating panel to the comparison page, development-only, written the project's way (a Stimulus controller in Hotwire apps; otherwise a small inline script). Every control sets a CSS custom property on the page root, so nothing reloads:

- heading font and body font: a shortlist of 4–6 fonts that suit the direction
- base font size and line height
- accent color
- neutral warmth: cool, neutral or warm grays
- corner radius
- spacing density: compact, comfortable or roomy
- shadows on/off
- dark mode preview, if the taste file says dark mode is in

A **Copy values** button copies the current settings as JSON, e.g.:

```json
{ "headingFont": "Fraunces", "bodyFont": "Source Serif 4", "baseSize": "17px", "lineHeight": 1.6,
  "accent": "#7b2d26", "warmth": "warm", "radius": "4px", "density": "comfortable", "shadows": false }
```

**CHECKPOINT:** the user pastes the JSON back.

## Step 5: Lock it in

1. **Tokens:** write the final values into the project's token source (Tailwind `@theme`, or CSS custom properties). Include dark values when dark mode is in. Check text contrast meets WCAG AA in every theme.
2. **DESIGN.md:** update or create it with:
   - the chosen direction in two or three sentences
   - the tokens (names, values, what each is for)
   - do and don't lists
   - the reference notes (or a link to `design/references/notes.md`)
3. **Component sheet:** a development-only page (e.g. `/design-lab/components`) built from the real tokens and component classes or partials, showing:
   - the type scale
   - buttons: primary, secondary, quiet, destructive; hover, focus and disabled states
   - inputs, selects and checkboxes, including error states
   - cards, lists and tables
   - navigation
   - flash and alert messages
   - empty, loading and error states
   - project-specific pieces named in DESIGN.md
4. **Clean up:** delete the comparison pages, tweaks panel and their routes; keep the component sheet.
5. Screenshot the component sheet at both widths, run the test suite, and commit.

**CHECKPOINT:** the user reviews the component sheet before any real page changes.
