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
// A broken file can leave epub.js waiting forever instead of failing, so after this long the reader says so.
const SLOW_OPEN = 20000
const SWIPE = 50

// Shows an EPUB one page at a time. epub.js downloads the whole file once, then renders it
// in a sandboxed iframe with the book's own scripts disabled.
export default class extends Controller {
  static targets = [ "viewer", "loading", "problem", "problemText", "chapters", "size", "bookmarks", "bookmarkButton", "bookmarkTemplate", "status" ]
  static values = { url: String, settingsUrl: String, progressUrl: String, bookmarksUrl: String, location: String, bookmarks: Array, font: String, size: Number, theme: String, flow: String, minSize: Number, maxSize: Number }

  async connect() {
    this.book = window.ePub(this.urlValue, { openAs: "epub" })
    this.bookmarks = this.bookmarksValue
    this.showBookmarks()

    // Still shown if the book opens late, in case it was only a large file on a slow connection.
    const slow = setTimeout(() => this.showProblem("This book is taking a long time to open."), SLOW_OPEN)
    try {
      // Chapters first, so the first page already knows which chapter it's in.
      this.addChapters((await this.book.loaded.navigation).toc)
      await this.render(this.locationValue || undefined)
    } catch {
      return this.showProblem("This book couldn't be opened. The file may be damaged.")
    } finally {
      clearTimeout(slow)
    }
    this.loadingTarget.remove()
    this.problemTarget.hidden = true
    this.locationsReady = this.loadLocations()
  }

  disconnect() {
    this.saveProgress(true)
    this.book?.destroy()
    // Turbo keeps <html> between pages, so the next page must not inherit the reader's theme.
    delete document.documentElement.dataset.theme
  }

  showProblem(message) {
    this.loadingTarget.hidden = true
    this.problemTextTarget.textContent = message
    this.problemTarget.hidden = false
  }

  // Switching tab or closing the window may be the last chance to save where the reader was.
  leave() {
    if (document.visibilityState === "hidden") this.saveProgress(true)
  }

  // Focus inside the book's iframe matches no selector out here (not even :focus-within), so the viewer is marked
  // instead and draws the usual focus ring. After a tick, because focus moves only once the event is handled.
  markFocus() {
    setTimeout(() => this.viewerTarget.toggleAttribute("data-focused", this.viewerTarget.contains(document.activeElement)))
  }

  // Shows the book in the current flow at place (the start if none). Changing the flow rebuilds it this way,
  // because epub.js doesn't switch an open rendition cleanly; the downloaded book is reused.
  async render(place) {
    this.rendition?.destroy()
    this.rendition = this.book.renderTo(this.viewerTarget, { width: "100%", height: "100%", flow: FLOWS[this.flowValue], spread: "none" })
    // Keys pressed while the book has focus fire inside its iframe, so they never reach the window.
    this.rendition.on("keydown", event => this.turn(event))
    this.rendition.on("touchstart", ({ changedTouches: [ touch ] }) => this.touch = touch && { x: touch.screenX, y: touch.screenY })
    this.rendition.on("touchend", event => this.swipe(event))
    this.rendition.on("relocated", location => this.relocated(location))
    // epub.js's iframes have no name, and the book is the one thing a screen reader must be able to find.
    this.rendition.on("rendered", (section, view) => view.iframe?.setAttribute("title", document.title))
    this.styleBook()
    await this.rendition.display(place)
    // The first display measures the chapter before its styles settle, which in Scroll mode lands above
    // the place; going there again once it's laid out lands on it.
    if (place) await this.rendition.display(place)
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
    // Clamped to the sizes User allows.
    const size = Math.min(this.maxSizeValue, Math.max(this.minSizeValue, this.sizeValue + step))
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

  // Books bring their own colors and fonts. Override them with the reader's: the page's colors for its theme
  // (data-theme on <html> picks them in application.css), on a transparent page, in the chosen font.
  styleBook() {
    document.documentElement.dataset.theme = this.themeValue
    // An iframe whose color-scheme differs from its page's gets an opaque background, so match it. Sepia is light.
    const scheme = { light: "light", sepia: "light", dark: "dark" }[this.themeValue] ?? (matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light")
    this.rendition.themes.default({
      html: { "color-scheme": `${scheme} !important`, background: "transparent !important" },
      body: { background: "transparent !important" },
      "body, body *": { color: `${getComputedStyle(this.viewerTarget).color} !important`, "font-family": `${FONTS[this.fontValue]} !important` },
      "p, li, blockquote, dd": { "line-height": "1.6 !important" }
    })
    this.rendition.themes.fontSize(`${this.sizeValue}%`)
    this.sizeTarget.textContent = `${this.sizeValue}%`
  }

  // The setting has already applied; this only remembers it, so a failed save isn't worth interrupting reading for.
  save(settings) {
    this.request("PATCH", this.settingsUrlValue, { user: settings })
  }

  // Percentages need epub.js to index the whole book, which takes a few seconds, so it's done once the book
  // is showing and kept in this browser. A book's file never changes, so neither does its index.
  async loadLocations() {
    const key = `locations:${this.progressUrlValue}`
    let saved
    try { saved = localStorage.getItem(key) } catch {}

    if (saved) {
      this.book.locations.load(saved)
    } else {
      await this.book.locations.generate(1600)
      try { localStorage.setItem(key, this.book.locations.save()) } catch {}
    }
    this.showPosition()
    this.saveProgress()
  }

  // Waits a second for the reader to settle, so paging or scrolling quickly sends one save, not dozens.
  relocated(location) {
    this.location = location
    this.chapter = this.chapterAt(location.start.index, this.pageRange(location))
    this.chaptersTarget.value = this.chapter?.value ?? ""
    this.markPage()
    this.showPosition()
    clearTimeout(this.saveTimer)
    this.saveTimer = setTimeout(() => this.saveProgress(), 1000)
  }

  // keepalive lets the request finish while the page is closing. Until the book is indexed there's
  // no percentage, so only the place is saved.
  saveProgress(keepalive = false) {
    clearTimeout(this.saveTimer)
    if (!this.location) return

    const book = { location: this.location.start.cfi, progress: this.progressAt(this.location) }
    const body = JSON.stringify(book)
    if (body === this.savedBody) return

    this.savedBody = body
    this.request("PATCH", this.progressUrlValue, { book }, keepalive)
  }

  // 100 at the end, otherwise from the location index; undefined (so left out of the JSON) until it's built.
  progressAt(location) {
    if (location.atEnd) return 100
    if (this.book.locations.length()) return Math.round(this.book.locations.percentageFromCfi(location.start.cfi) * 100)
  }

  request(method, url, body, keepalive = false) {
    return fetch(url, {
      method,
      keepalive,
      headers: { "Content-Type": "application/json", "Accept": "application/json", "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content },
      body: body && JSON.stringify(body)
    })
  }

  // Adds a bookmark for the page showing, or removes the one already on it.
  async toggleBookmark() {
    const marked = this.pageBookmark()
    if (marked) return this.deleteBookmark(marked)

    const location = this.location
    if (!location) return
    // Bookmarks are listed in reading order, which needs the page's percentage.
    await this.locationsReady
    this.addBookmark({ location: location.start.cfi, label: this.pageLabel(location), progress: this.progressAt(location) })
  }

  async addBookmark(bookmark) {
    const response = await this.request("POST", this.bookmarksUrlValue, { bookmark })
    const body = await response.json().catch(() => ({}))
    if (!response.ok) return this.say(body.error ?? "Bookmark couldn't be added. Please try again.")

    this.bookmarks = [ ...this.bookmarks, body ].sort((a, b) => a.progress - b.progress)
    this.showBookmarks()
    this.say("Bookmark added.")
    return body
  }

  // Undo adds it back as a new bookmark (the server can't revive the old one), note included.
  async restoreBookmark({ location, label, progress, note }) {
    const bookmark = await this.addBookmark({ location, label, progress })
    if (bookmark && note) {
      await this.request("PATCH", this.bookmarkUrl(bookmark), { bookmark: { note } })
      bookmark.note = note
      this.showBookmarks()
    }
  }

  removeBookmark(event) {
    this.deleteBookmark(this.bookmarkFor(event))
  }

  async deleteBookmark(bookmark) {
    const response = await this.request("DELETE", this.bookmarkUrl(bookmark))
    if (!response.ok) return this.say("Bookmark couldn't be removed. Please try again.")

    this.bookmarks = this.bookmarks.filter(other => other !== bookmark)
    this.showBookmarks()
    this.say("Bookmark removed.", () => this.restoreBookmark(bookmark))
  }

  goToBookmark(event) {
    this.place = null
    this.rendition.display(this.bookmarkFor(event).location)
    event.target.closest("details").open = false
  }

  async saveNote(event) {
    const bookmark = this.bookmarkFor(event)
    const response = await this.request("PATCH", this.bookmarkUrl(bookmark), { bookmark: { note: event.target.value } })
    if (!response.ok) return this.say("Note couldn't be saved. Please try again.")

    bookmark.note = event.target.value
    this.say("Note saved.")
  }

  showBookmarks() {
    this.bookmarksTarget.replaceChildren(...this.bookmarks.map(bookmark => {
      const item = this.bookmarkTemplateTarget.content.firstElementChild.cloneNode(true)
      item.dataset.id = bookmark.id
      item.querySelector("button").textContent = `${bookmark.label} · ${bookmark.progress}%`
      item.querySelector("input").value = bookmark.note ?? ""
      return item
    }))
    this.markPage()
  }

  // Fills the Bookmark button when the page showing has one.
  markPage() {
    this.bookmarkButtonTarget.setAttribute("aria-pressed", Boolean(this.pageBookmark()))
  }

  // A bookmark anywhere on the page showing, not only at its first word: reflowed text moves page breaks.
  pageBookmark() {
    if (!this.location) return

    const cfi = new window.ePub.CFI()
    const { start, end } = this.location
    return this.bookmarks.find(({ location }) => cfi.compare(start.cfi, location) <= 0 && cfi.compare(location, end.cfi) <= 0)
  }

  // The chapter's name and the page's first words, e.g. "Chapter 3: It was a dark and stormy…"
  pageLabel(location) {
    const page = this.pageRange(location)
    if (!page) return "Untitled page"

    const words = page.toString().replace(/\s+/g, " ").trim().slice(0, 60)
    return [ this.chapterAt(location.start.index, page)?.text.trim(), words && `${words}…` ].filter(Boolean).join(": ").slice(0, 255) || "Untitled page"
  }

  // The page showing as a DOM range, or nothing when epub.js can't map it.
  pageRange({ start, end }) {
    const from = this.rendition.getRange(start.cfi)
    if (!from) return

    const to = this.rendition.getRange(end.cfi) ?? from
    const page = from.startContainer.ownerDocument.createRange()
    page.setStart(from.startContainer, from.startOffset)
    page.setEnd(to.endContainer, to.endOffset)
    return page
  }

  // The Chapters option for the last chapter that starts before the page ends. One file can hold several
  // chapters, and one chapter can run over several files.
  chapterAt(index, page) {
    return [ ...this.chaptersTarget.options ].findLast(({ value }) => {
      const at = value && this.book.spine.get(value)?.index
      if (at === undefined || at === "" || at > index) return false
      if (at < index || !page) return true

      const heading = page.startContainer.ownerDocument.getElementById(value.split("#")[1])
      return !heading || page.comparePoint(heading, 0) <= 0
    })
  }

  bookmarkFor(event) {
    return this.bookmarks.find(bookmark => bookmark.id === Number(event.target.closest("li").dataset.id))
  }

  bookmarkUrl(bookmark) {
    return `${this.bookmarksUrlValue}/${bookmark.id}`
  }

  // Shows a short message under the book, with an Undo button when one is given, then goes back to the position.
  say(message, undo) {
    const button = undo && Object.assign(document.createElement("button"), {
      type: "button", textContent: "Undo", className: "link ml-2 cursor-pointer font-semibold",
      onclick: () => { this.clearMessage(); undo() }
    })
    this.statusTarget.replaceChildren(...[ message, button ].filter(Boolean))
    clearTimeout(this.statusTimer)
    this.statusTimer = setTimeout(() => this.clearMessage(), undo ? 8000 : 5000)
  }

  clearMessage() {
    clearTimeout(this.statusTimer)
    this.statusTimer = null
    this.showPosition()
  }

  // Where the reader is, e.g. "Chapter III · 34%", unless a message is showing. The % waits for the location index.
  showPosition() {
    if (this.statusTimer || !this.location) return

    const progress = this.progressAt(this.location)
    this.statusTarget.textContent = [ this.chapter?.text.trim(), progress !== undefined && `${progress}%` ].filter(Boolean).join(" · ")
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

  // A sideways swipe turns the page in Paged mode; in Scroll mode the finger scrolls.
  swipe({ changedTouches: [ touch ] }) {
    if (this.flowValue !== "paged" || !this.touch || !touch) return

    const across = touch.screenX - this.touch.x
    if (Math.abs(across) < SWIPE || Math.abs(across) < Math.abs(touch.screenY - this.touch.y)) return
    across < 0 ? this.next() : this.prev()
  }

  // The select then follows the reader from chapter to chapter (see relocated).
  jump() {
    if (!this.chaptersTarget.value) return

    this.place = null
    this.rendition.display(this.chaptersTarget.value)
  }

  addChapters(toc) {
    this.chaptersTarget.append(...this.chapterOptions(toc))
    this.chaptersTarget.hidden = toc.length === 0
  }

  // Sub-chapters are indented under their chapter with a special widespace and the function is called recurssively again so that its schildren can also be added to the array.
  chapterOptions(items, depth = 0) {
    return items.flatMap(item => [
      new Option(`${" ".repeat(depth)}${item.label.trim()}`, item.href),
      ...this.chapterOptions(item.subitems ?? [], depth + 1)
    ])
  }
}
