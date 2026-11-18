import { Controller } from "@hotwired/stimulus"

// Closes a <details> menu on a click outside it or on Escape, as menus usually behave.
export default class extends Controller {
  close(event) {
    if (!this.element.open || (event.type == "click" && this.element.contains(event.target))) return

    this.element.open = false
    if (event.type == "keydown") this.element.querySelector("summary").focus()
  }
}
