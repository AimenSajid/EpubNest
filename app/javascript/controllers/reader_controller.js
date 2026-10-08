import { Controller } from "@hotwired/stimulus"
import "jszip"
import "epubjs"

// Shows an EPUB one page at a time. epub.js downloads the whole file once, then renders it
// in a sandboxed iframe with the book's own scripts disabled.
export default class extends Controller {
  static targets = [ "viewer", "chapters" ]
  static values = { url: String }

  async connect() {
    this.book = window.ePub(this.urlValue, { openAs: "epub" })
    this.rendition = this.book.renderTo(this.viewerTarget, { width: "100%", height: "100%", flow: "paginated", spread: "none" })
    this.matchAppColors()
    // Keys pressed while the book has focus fire inside its iframe, so they never reach the window.
    this.rendition.on("keydown", event => this.turn(event))

    try {
      await this.rendition.display()
      this.addChapters((await this.book.loaded.navigation).toc)
    } catch {
      this.viewerTarget.textContent = "This book couldn't be opened."
    }
  }

  disconnect() {
    this.book?.destroy()
  }

  // Books bring their own black text and white (or no) background, which clash with the app's theme.
  // Use the app's ink color on its background instead, so dark mode reads well too.
  matchAppColors() {
    const ink = getComputedStyle(this.element).color
    this.rendition.themes.default({
      "html, body": { background: "transparent !important" },
      "body, body *": { color: `${ink} !important` }
    })
  }

  prev() {
    this.rendition.prev()
  }

  next() {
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
