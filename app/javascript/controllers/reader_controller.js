import { Controller } from "@hotwired/stimulus"
import "jszip"
import "epubjs"

// The CSS font stack for each of User::READER_FONTS.
const FONTS = {
  serif: 'ui-serif, Georgia, Cambria, "Times New Roman", Times, serif',
  sans: "ui-sans-serif, system-ui, sans-serif",
  mono: "ui-monospace, SFMono-Regular, Menlo, Consolas, monospace"
}
const SIZE_STEP = 10
// The epub.js flow for each of User::READER_FLOWS. "scrolled-doc" scrolls one chapter; Prev / Next change chapter.
const FLOWS = { paged: "paginated", scroll: "scrolled-doc" }

// Shows an EPUB one page at a time. epub.js downloads the whole file once, then renders it
// in a sandboxed iframe with the book's own scripts disabled.
export default class extends Controller {
  static targets = [ "viewer", "chapters", "size" ]
  static values = { url: String, settingsUrl: String, font: String, size: Number, theme: String, flow: String, minSize: Number, maxSize: Number }

  async connect() {
    this.book = window.ePub(this.urlValue, { openAs: "epub" })

    try {
      await this.render()
      this.addChapters((await this.book.loaded.navigation).toc)
    } catch {
      this.viewerTarget.textContent = "This book couldn't be opened."
    }
  }

  disconnect() {
    this.book?.destroy()
  }

  // Shows the book in the current flow at place (the start if none). Changing the flow rebuilds it this way,
  // because epub.js doesn't switch an open rendition cleanly; the downloaded book is reused.
  render(place) {
    this.rendition?.destroy() 
    this.rendition = this.book.renderTo(this.viewerTarget, { width: "100%", height: "100%", flow: FLOWS[this.flowValue], spread: "none" })
    // Keys pressed while the book has focus fire inside its iframe, so they never reach the window.
    this.rendition.on("keydown", event => this.turn(event))
    this.styleBook()
    return this.rendition.display(place)
  }

  changeFont(event) {
    this.fontValue = event.target.value
    this.restyle()
    this.save({ reader_font: this.fontValue })
  }

  smaller() {
    this.resize(-SIZE_STEP)
  }

  larger() {
    this.resize(SIZE_STEP)
  }

  resize(step) {
    const size = Math.min(this.maxSizeValue, Math.max(this.minSizeValue, this.sizeValue + step)) //Getting max between new size and min_size allowed so it doesn't go below min_size and then min with max_size so it doesn't go over max size
    if (size === this.sizeValue) return

    this.sizeValue = size
    this.restyle()
    this.save({ reader_font_size: size })
  }

  changeTheme(event) {
    this.themeValue = event.target.value
    this.restyle()
    this.save({ reader_theme: this.themeValue })
  }

  changeFlow(event) {
    const place = this.place ?? this.rendition.location?.start.cfi
    this.place = null // place is the specific place our book was on in th reader. we get it using cfi.
    this.flowValue = event.target.value
    this.render(place)
    this.save({ reader_flow: this.flowValue })
  }

  // Reflowed text keeps its old scroll offset, which now points at another page (or past the end),
  // so go back to where the reader was once the reflow is done. The place is kept across several
  // changes in a row, so they don't creep back a page each; turning a page forgets it.
  restyle() {
    this.place ??= this.rendition.location?.start.cfi
    this.styleBook()
    if (this.place) requestAnimationFrame(() => this.rendition.display(this.place))
  }

  // Books bring their own colors and fonts. Override them with the reader's: the book box's colors
  // for its color-scheme (light-dark() in the palette), on a transparent page, in the chosen font.
  styleBook() {
    this.viewerTarget.style.colorScheme = this.themeValue === "system" ? "" : this.themeValue
    // An iframe whose color-scheme differs from its page's gets an opaque background, so match it.
    const scheme = this.themeValue === "system" ? (matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light") : this.themeValue
    this.rendition.themes.default({
      html: { "color-scheme": `${scheme} !important`, background: "transparent !important" },
      body: { background: "transparent !important" },
      "body, body *": { color: `${getComputedStyle(this.viewerTarget).color} !important`, "font-family": `${FONTS[this.fontValue]} !important` }
    })
    this.rendition.themes.fontSize(`${this.sizeValue}%`)
    this.sizeTarget.textContent = `${this.sizeValue}%`
  }

  // The setting has already applied; this only remembers it, so a failed save isn't worth interrupting reading for.
  save(settings) {
    fetch(this.settingsUrlValue, {
      method: "PATCH",
      headers: { "Content-Type": "application/json", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content },
      body: JSON.stringify({ user: settings })
    })
  }

  prev() {
    this.place = null
    this.rendition.prev()
  }

  next() {
    this.place = null
    this.rendition.next()
  }

  turn(event) {
    if (event.target.closest?.("input, select, textarea")) return
    if (event.key === "ArrowLeft") this.prev()
    if (event.key === "ArrowRight") this.next()
  }

  // Goes back to the "Chapters" prompt afterwards, since the reader may page on past that chapter.
  jump() {
    if (!this.chaptersTarget.value) return

    this.place = null
    this.rendition.display(this.chaptersTarget.value)
    this.chaptersTarget.value = ""
  }

  addChapters(toc) {
    this.chaptersTarget.append(...this.chapterOptions(toc))
    this.chaptersTarget.hidden = toc.length === 0
  }

  // Sub-chapters are indented under their chapter.
  chapterOptions(items, depth = 0) {
    return items.flatMap(item => [
      new Option(`${" ".repeat(depth)}${item.label.trim()}`, item.href),
      ...this.chapterOptions(item.subitems ?? [], depth + 1)
    ])
  }
}
