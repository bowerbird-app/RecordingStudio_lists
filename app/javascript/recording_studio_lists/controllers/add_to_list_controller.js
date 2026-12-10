import { Controller } from "@hotwired/stimulus"

const TOOLS = {
  list: "list_lists",
  add: "add_to_list",
  remove: "remove_from_list",
  create: "create_list"
}

export default class extends Controller {
  static targets = ["row", "locked"]
  static values = {
    mcp: { type: Boolean, default: false },
    recordingId: { type: String, default: "" },
    menuId: { type: String, default: "" }
  }

  connect() {
    this.bindMenu()
    if (this.mcpValue) this.watchDropdown()
  }

  bindMenu() {
    const found = this.menuIdValue ? document.getElementById(this.menuIdValue) : null
    if (found === this.menu && this.menu) return
    this.menu?.removeEventListener("click", this.boundMenuClick, true)
    this.revealButton?.removeEventListener("click", this.boundReveal)
    this.createForm?.removeEventListener("submit", this.boundCreate)
    this.nameInput?.removeEventListener("input", this.boundClearError)
    this.menu = found
    if (!this.menu) return
    this.revealButton = this.menu.querySelector("[data-recording-studio-lists--add-to-list-target='reveal']")
    this.createPanel = this.menu.querySelector("[data-recording-studio-lists--add-to-list-target='create-panel']")
    this.createForm = this.menu.querySelector("[data-recording-studio-lists--add-to-list-target='create']")
    this.nameInput = this.createForm?.querySelector("[data-recording-studio-lists--add-to-list-target='name']")
    this.errorMessage = this.createForm?.querySelector("[data-recording-studio-lists--add-to-list-target='error']")
    this.divider = this.menu.querySelector("[data-recording-studio-lists--add-to-list-target='divider']")
    this.emptyMessage = this.menu.querySelector("[data-recording-studio-lists--add-to-list-target='empty']")
    this.boundReveal = (event) => this.reveal(event)
    this.boundCreate = (event) => this.create(event)
    this.boundClearError = () => this.clearError()
    this.boundMenuClick = (event) => this.onMenuClick(event)
    this.revealButton?.addEventListener("click", this.boundReveal)
    this.createForm?.addEventListener("submit", this.boundCreate)
    this.nameInput?.addEventListener("input", this.boundClearError)
    this.menu.addEventListener("click", this.boundMenuClick, true)
  }

  disconnect() {
    this.revealButton?.removeEventListener("click", this.boundReveal)
    this.createForm?.removeEventListener("submit", this.boundCreate)
    this.nameInput?.removeEventListener("input", this.boundClearError)
    this.menu?.removeEventListener("click", this.boundMenuClick, true)
    this.openObserver?.disconnect()
  }

  blankNameMessage() {
    return this.createForm?.dataset.blankName || "Name can't be blank."
  }

  saveFailedMessage() {
    return this.createForm?.dataset.saveFailed || "That didn't save. Try again."
  }

  clearError() {
    if (this.errorMessage) this.errorMessage.textContent = ""
  }

  reveal(event) {
    event.preventDefault()
    event.stopPropagation()
    this.clearError()
    if (!this.createPanel.hidden) {
      this.createPanel.hidden = true
      return
    }

    this.createPanel.hidden = false
    this.nameInput?.focus()
  }

  async create(event) {
    event.preventDefault()
    event.stopPropagation()
    if (this.createForm.dataset.pending === "true") return

    const name = this.nameInput.value.trim()
    if (name === "") {
      this.errorMessage.textContent = this.blankNameMessage()
      return
    }

    this.createForm.dataset.pending = "true"
    this.clearError()
    try {
      if (this.mcpValue) {
        const created = await this.send(TOOLS.create, { name })
        this.nameInput.value = ""
        try {
          await this.addCreatedList(created)
          this.errorMessage.textContent = ""
          this.createPanel.hidden = true
        } catch (error) {
          this.errorMessage.textContent = error.message
        }
        await this.refreshLists()
        return
      }

      const token = document.querySelector("meta[name='csrf-token']")?.content
      const response = await this.send(this.createForm.action, new FormData(this.createForm), {
        "Accept": "application/json",
        "X-CSRF-Token": token || "",
        "X-Lists-Menu": "1"
      })
      const payload = await response.json().catch(() => ({}))
      if (!response.ok) {
        this.errorMessage.textContent = payload.error || this.saveFailedMessage()
        return
      }

      this.insertList(payload)
      this.nameInput.value = ""
      this.errorMessage.textContent = ""
      const key = this.createForm.querySelector("[name='idempotency_key']")
      if (key) key.value = crypto.randomUUID()
      this.createPanel.hidden = true
    } catch (error) {
      if (!this.mcpValue) throw error
      this.errorMessage.textContent = error.message
    } finally {
      delete this.createForm.dataset.pending
    }
  }

  addCreatedList(created) {
    const listId = created && created.id
    if (!listId) throw new Error(this.saveFailedMessage())

    return this.send(TOOLS.add, {
      id: listId,
      recording_id: this.recordingId()
    })
  }

  insertList(list) {
    const fragment = this.rowTarget.content.cloneNode(true)
    const form = fragment.querySelector("form")
    const button = fragment.querySelector("[data-flat-pack-dropdown-item]")
    const formId = `add-to-list-new-${list.id}`
    form.id = formId
    form.action = list.remove_url
    form.dataset.addUrl = list.add_url
    form.dataset.removeUrl = list.remove_url
    button.setAttribute("form", formId)
    button.removeAttribute("role")
    button.querySelector("span").textContent = list.name
    this.element.append(form)
    const anchor = this.divider || this.revealButton
    anchor.parentElement.insertBefore(button, anchor)
    this.divider?.classList.remove("hidden")
    if (this.emptyMessage) this.emptyMessage.hidden = true
  }

  onMenuClick(event) {
    const item = event.target.closest("[data-flat-pack-dropdown-item][form]")
    if (!item || !this.menu.contains(item)) return

    event.preventDefault()
    event.stopPropagation()
    this.toggle(event, item)
  }

  async toggle(event, item) {
    const form = document.getElementById(item?.getAttribute("form") || "")
    if (!form || item.dataset.pending === "true") return

    event.preventDefault()
    item.dataset.pending = "true"
    try {
      if (this.mcpValue) {
        if (!item.dataset.listId) return
        const pressed = !item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")?.hasAttribute("hidden")
        await this.send(pressed ? TOOLS.remove : TOOLS.add, {
          id: item.dataset.listId,
          recording_id: this.recordingId()
        })
        await this.refreshLists()
        return
      }

      const token = document.querySelector("meta[name='csrf-token']")?.content
      const response = await this.send(form.action, new FormData(form), {
        "Accept": "text/html",
        "X-CSRF-Token": token || "",
        "X-Lists-Menu": "1"
      })
      if (!response.ok) return

      this.flip(item, form)
    } catch (error) {
      if (!this.mcpValue) throw error
      this.errorMessage.textContent = error.message
    } finally {
      delete item.dataset.pending
    }
  }

  flip(item, form) {
    const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
    const removing = form.querySelector("[name='_method']")?.value === "delete"
    if (removing) {
      mark?.setAttribute("hidden", "")
      form.setAttribute("action", form.dataset.addUrl)
      form.querySelector("[name='_method']")?.remove()
      return
    }

    mark?.removeAttribute("hidden")
    form.setAttribute("action", form.dataset.removeUrl)
    if (!form.querySelector("[name='_method']")) {
      const input = document.createElement("input")
      input.type = "hidden"
      input.name = "_method"
      input.value = "delete"
      form.prepend(input)
    }
  }

  async send(urlOrAlias, body, headers) {
    if (this.mcpValue) {
      return window.mcpUI.callTool(urlOrAlias, body, { applyRecord: false })
    }

    return fetch(urlOrAlias, {
      method: "POST",
      body,
      headers,
      credentials: "same-origin"
    })
  }

  recordingId() {
    const written = this.recordingIdValue
    if (written && written !== "$record.id") return written
    return window.mcpUI?.data()?.id
  }

  watchDropdown() {
    this.triggerButton = this.element.querySelector("[data-flat-pack--button-dropdown-target='trigger']")
    if (!this.triggerButton || typeof MutationObserver !== "function") return

    this.openObserver = new MutationObserver(() => {
      if (this.triggerButton.getAttribute("aria-expanded") === "true") this.onMenuOpen()
    })
    this.openObserver.observe(this.triggerButton, { attributes: true, attributeFilter: ["aria-expanded"] })
  }

  onMenuOpen() {
    if (!this.mcpValue) return
    this.bindMenu()
    this.prepareCard()
  }

  async prepareCard() {
    try {
      await this.whenMcpUiReady()
      await this.refreshLists()
    } catch (error) {
      if (this.errorMessage) this.errorMessage.textContent = error.message
    }
  }

  whenMcpUiReady() {
    if (window.mcpUI) return Promise.resolve()

    return new Promise((resolve) => {
      const done = () => resolve()
      document.addEventListener("mcp-ui:ready", done, { once: true })
      if (window.mcpUI) {
        document.removeEventListener("mcp-ui:ready", done)
        done()
      }
    })
  }

  async refreshLists() {
    const payload = await this.send(TOOLS.list, { recording_id: this.recordingId() })
    this.paintLists(payload?.records || [])
  }

  paintLists(records) {
    this.rowItems().forEach((item) => item.remove())
    this.membershipForms().forEach((form) => form.remove())
    records.forEach((record) => this.paintList(record))
    const empty = records.length === 0
    if (this.emptyMessage) this.emptyMessage.hidden = !empty
    this.divider?.classList.toggle("hidden", empty)
    this.syncTrigger(records.some((record) => record.contains === true))
  }

  paintList(record) {
    const editable = record.editable === true
    const fragment = (editable ? this.rowTarget : this.lockedTarget).content.cloneNode(true)
    const form = fragment.querySelector("form")
    const button = fragment.querySelector("[data-flat-pack-dropdown-item]")
    const label = button.querySelector("span")
    const mark = button.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
    const formId = `add-to-list-card-${record.id}`
    if (label) label.textContent = record.name == null ? "" : String(record.name)
    if (record.contains) mark?.removeAttribute("hidden")
    else mark?.setAttribute("hidden", "")
    button.dataset.listId = record.id
    if (editable && form) {
      form.id = formId
      button.setAttribute("form", formId)
      this.element.append(form)
    } else {
      form?.remove()
      button.removeAttribute("form")
      button.disabled = true
    }
    const anchor = this.emptyMessage || this.divider || this.revealButton
    anchor.parentElement.insertBefore(button, this.emptyMessage || this.divider || this.revealButton)
  }

  syncTrigger(on) {
    if (!this.mcpValue) return

    const outline = this.element.querySelector("[data-recording-studio-lists-trigger='outline']")
    const solid = this.element.querySelector("[data-recording-studio-lists-trigger='solid']")
    const trigger = outline?.closest("button") || solid?.closest("button")
    if (trigger) trigger.setAttribute("aria-pressed", on ? "true" : "false")
    if (!outline || !solid) return

    if (on) {
      outline.setAttribute("hidden", "")
      solid.removeAttribute("hidden")
    } else {
      outline.removeAttribute("hidden")
      solid.setAttribute("hidden", "")
    }
  }

  rowItems() {
    return [...this.menu.querySelectorAll("[data-flat-pack-dropdown-item]")].filter((item) => {
      return item !== this.revealButton
    })
  }

  membershipForms() {
    return [...this.element.querySelectorAll("form[id^='add-to-list-']")].filter((form) => {
      return !form.closest("template") && form !== this.createForm
    })
  }
}
