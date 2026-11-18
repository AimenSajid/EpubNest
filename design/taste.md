# Taste

## Never
- Purple/blue gradients, gradient text, glassmorphism, glowing or neon shadows
- Rows of three icon cards; 2x2 feature grids
- Pill-shaped everything; emoji used as icons
- Heavy drop shadows on every card; borders and shadows together everywhere
- Everything centered; generic "Welcome to ___" hero sections
- More than one accent color; pure #000 text on pure #fff for long reading
- Bouncy or attention-seeking animation
- Buzzword copy: "Supercharge", "Seamless", "Unlock", "Elevate", "Effortless"
- Placeholder or lorem ipsum content in anything shown to me

## Always
- Content first: in EpubNest the books and the text are the interface; decoration is minimal
- Typography carries the design: a clear type scale and at most 2 font families
- One accent color plus tinted (not pure gray) neutrals
- Clear hierarchy: one obvious primary action per screen
- Library can be fairly dense; reader is calm and roomy
- Every list and form has empty, loading and error states
- Plain, specific button labels and messages ("Upload EPUB", not "Get started")
- Works on mobile; text contrast meets WCAG AA; visible keyboard focus
- Motion: subtle. Short fades (150–200 ms) on hover, focus and opening menus; no page-turn or entrance animations; nothing moves under `prefers-reduced-motion`

## Products whose look I like
- Apple Books, Libby, Oku, iA Writer, Are.na (notes in `design/references/notes.md`)

## Decisions
- Dark mode: yes, following the OS
- Reader themes: light / sepia / dark (plus System, which follows the OS)
- Mobile: fully responsive; phone and desktop are both first-class, including the iPhone notch and home bar

## Done means
Impeccable audit passes, it works at 390px and 1440px, RSpec is green, and I'd be happy to show it to someone. Stop polishing there.
