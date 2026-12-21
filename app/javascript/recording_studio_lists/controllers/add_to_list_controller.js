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
    menuId: { type: String, default: "" },
    frameId: { type: String, default: "" }
  }

  connect() {
    this.bindMenu()
    this.watchDropdown()
    this.watchFrame()
    if (this.mcpValue) {
      this.watchFormError()
      this.preloadLists()
    }
  }

  bindMenu() {
    const found = this.menuIdValue ? document.getElementById(this.menuIdValue) : null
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
    this.loadingMessage = this.menu.querySelector("[data-recording-studio-lists--add-to-list-target='loading']")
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
    this.unwatchFormError()
    this.unwatchFrame()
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
    this.syncTrigger(true)
  }

  onMenuClick(event) {
    const item = event.target.closest("[data-flat-pack-dropdown-item][form]")
    if (!item || !this.menu.contains(item)) return

    event.preventDefault()
    event.stopPropagation()
    return this.toggle(event, item)
  }

  async toggle(event, item) {
    const form = document.getElementById(item?.getAttribute("form") || "")
    if (!form || item.dataset.pending === "true") return

    event.preventDefault()
    item.dataset.pending = "true"
    try {
      if (this.mcpValue) {
        if (!item.dataset.listId) return
        const checked = this.rowChecked(item)
        this.lockRow(item)
        this.setRowChecked(item, !checked)
        this.syncTrigger(this.anyChecked())
        this.inflightToggle = { item, checked }
        let committed = false
        try {
          await this.send(checked ? TOOLS.remove : TOOLS.add, {
            id: item.dataset.listId,
            recording_id: this.recordingId()
          })
          committed = true
          if (this.inflightToggle?.item !== item) return
          this.unlockRow(item)
          delete item.dataset.pending
          await this.refreshLists()
        } catch (error) {
          if (!committed && this.inflightToggle?.item === item) {
            this.rollbackToggle(item, checked, error)
          } else if (this.errorMessage) {
            this.errorMessage.textContent = this.toolResultError(error).message
          }
        } finally {
          if (this.inflightToggle?.item === item) this.inflightToggle = null
        }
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
      this.syncTrigger(this.anyChecked())
    } catch (error) {
      if (!this.mcpValue) throw error
      this.errorMessage.textContent = error.message
    } finally {
      this.unlockRow(item)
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
      const result = await window.mcpUI.callTool(urlOrAlias, body, { applyRecord: false })
      if (this.failedToolResult(result)) throw this.toolResultError(result)
      return result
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
    const data = window.mcpUI?.data?.()
    const listed = data?.list_recording_id
    if (typeof listed === "string" && listed !== "") return listed
    return data?.id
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
    this.bindMenu()
    if (this.mcpValue) {
      this.prepareCard()
      return
    }
    this.loadMenuFrame()
  }

  watchFrame() {
    if (!this.frameIdValue) return

    this.boundFrameLoad = (event) => this.onFrameLoad(event)
    document.addEventListener("turbo:frame-load", this.boundFrameLoad)
  }

  unwatchFrame() {
    if (!this.boundFrameLoad) return
    document.removeEventListener("turbo:frame-load", this.boundFrameLoad)
  }

  onFrameLoad(event) {
    if (event.target?.id !== this.frameIdValue) return
    this.bindMenu()
  }

  loadMenuFrame() {
    const frame = this.menuFrame()
    if (!frame) return
    if (!frame.getAttribute("src") && frame.dataset.src) frame.setAttribute("src", frame.dataset.src)
    if (typeof frame.reload === "function" && frame.hasAttribute("complete")) frame.reload()
  }

  menuFrame() {
    if (!this.frameIdValue) return null
    return document.getElementById(this.frameIdValue)
  }

  preloadLists() {
    this.prepareCard()
  }

  async prepareCard() {
    try {
      await this.whenMcpUiReady()
      this.bindMenu()
      this.paintFromWidgetData()
      this.showLoadingIfWaiting()
      await this.refreshLists()
    } catch (error) {
      if (this.errorMessage) this.errorMessage.textContent = error.message
      this.showLoadingIfWaiting()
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
    const token = (this.fetchToken = (this.fetchToken || 0) + 1)
    const payload = await this.send(TOOLS.list, { recording_id: this.recordingId() })
    if (token !== this.fetchToken) return
    this.listsLoaded = true
    this.paintLists(this.listRecords(payload))
  }

  listRecords(payload) {
    if (Array.isArray(payload?.records)) return payload.records
    if (Array.isArray(payload?.result?.records)) return payload.result.records
    return []
  }

  paintFromWidgetData() {
    const data = window.mcpUI?.data?.()
    const rows = this.widgetListRecords(data)
    if (!rows.length) return
    this.listsLoaded = true
    this.paintLists(rows)
  }

  widgetListRecords(data) {
    if (!data || typeof data !== "object") return []
    if (Array.isArray(data.lists)) return data.lists.filter((row) => this.listRecordShape(row))
    return []
  }

  listRecordShape(row) {
    return !!(row && typeof row === "object" && row.id != null && row.name != null)
  }

  paintLists(records) {
    const rows = records || []
    const focused = this.focusedRow()
    const items = new Map()
    this.rowItems().forEach((item) => {
      const id = this.listIdFrom(item)
      if (id) items.set(id, item)
      else item.remove()
    })

    const keep = new Set(rows.map((record) => String(record.id)))
    items.forEach((item, id) => {
      if (keep.has(id)) return
      this.membershipFormFor(item)?.remove()
      item.remove()
      items.delete(id)
    })

    rows.forEach((record) => {
      const id = String(record.id)
      const item = items.get(id)
      if (item) this.updateList(item, record)
      else items.set(id, this.insertPaintedList(record))
    })

    this.orderListRows(rows.map((record) => items.get(String(record.id))))
    const empty = rows.length === 0
    if (this.loadingMessage) this.loadingMessage.hidden = true
    if (this.emptyMessage) this.emptyMessage.hidden = !empty
    this.divider?.classList.toggle("hidden", empty)
    this.syncTrigger(this.anyChecked() || rows.some((record) => this.contains(record)))
    if (focused && this.menu.contains(focused)) focused.focus()
  }

  listIdFrom(item) {
    const id = item.dataset.listId
    return id ? String(id) : ""
  }

  focusedRow() {
    const active = document.activeElement
    if (!active || !this.menu?.contains(active)) return null
    return active.closest("[data-flat-pack-dropdown-item]")
  }

  membershipFormFor(item) {
    const id = item.getAttribute("form")
    return id ? document.getElementById(id) : null
  }

  orderListRows(items) {
    const anchor = this.loadingMessage || this.emptyMessage || this.divider || this.revealButton
    const parent = anchor.parentElement
    items.forEach((item) => {
      if (item.nextSibling !== anchor) parent.insertBefore(item, anchor)
    })
  }

  insertPaintedList(record) {
    const editable = record.editable === true
    const fragment = (editable ? this.rowTarget : this.lockedTarget).content.cloneNode(true)
    const form = fragment.querySelector("form")
    const button = fragment.querySelector("[data-flat-pack-dropdown-item]")
    this.applyListState(button, form, record)
    if (editable && form) this.element.append(form)
    else form?.remove()
    const anchor = this.loadingMessage || this.emptyMessage || this.divider || this.revealButton
    anchor.parentElement.insertBefore(button, anchor)
    return button
  }

  updateList(button, record) {
    const editable = record.editable === true
    let form = this.membershipFormFor(button)
    if (editable && !form) {
      const fragment = this.rowTarget.content.cloneNode(true)
      form = fragment.querySelector("form")
      if (form) this.element.append(form)
    }
    if (!editable && form) {
      form.remove()
      form = null
    }
    this.applyListState(button, form, record)
  }

  applyListState(button, form, record) {
    const editable = record.editable === true
    const formId = `add-to-list-card-${record.id}`
    const label = button.querySelector("span")
    const mark = button.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
    if (label) label.textContent = record.name == null ? "" : String(record.name)
    if (button.dataset.pending !== "true") {
      if (this.contains(record)) mark?.removeAttribute("hidden")
      else mark?.setAttribute("hidden", "")
    }
    button.dataset.listId = record.id
    if (editable && form) {
      form.id = formId
      button.setAttribute("form", formId)
      if (button.dataset.pending !== "true") {
        button.disabled = false
        button.removeAttribute("disabled")
        button.classList.remove("opacity-50", "cursor-not-allowed")
      }
    } else {
      button.removeAttribute("form")
      button.disabled = true
      button.setAttribute("disabled", "")
      button.classList.add("opacity-50", "cursor-not-allowed")
    }
  }

  syncTrigger(on) {
    this.paintTrigger(this.element, on)
    this.siblingRoots().forEach((root) => this.paintTrigger(root, on))
  }

  siblingRoots() {
    const recordingId = this.recordingId()
    if (!recordingId) return []

    return [...document.querySelectorAll("[data-controller~='recording-studio-lists--add-to-list']")].filter((root) => {
      return root !== this.element &&
        root.getAttribute("data-recording-studio-lists--add-to-list-recording-id-value") === recordingId
    })
  }

  paintTrigger(root, on) {
    const outline = root.querySelector("[data-recording-studio-lists-trigger='outline']")
    const solid = root.querySelector("[data-recording-studio-lists-trigger='solid']")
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

  contains(record) {
    return record?.contains === true
  }

  rowChecked(item) {
    return !item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")?.hasAttribute("hidden")
  }

  setRowChecked(item, on) {
    const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
    if (on) mark?.removeAttribute("hidden")
    else mark?.setAttribute("hidden", "")
  }

  lockRow(item) {
    item.disabled = true
    item.setAttribute("disabled", "")
  }

  unlockRow(item) {
    if (!item || item.dataset.pending !== "true") return
    item.disabled = false
    item.removeAttribute("disabled")
  }

  anyChecked() {
    return this.rowItems().some((item) => item.hasAttribute("form") && this.rowChecked(item))
  }

  rollbackToggle(item, checked, error) {
    this.setRowChecked(item, checked)
    this.syncTrigger(this.anyChecked())
    if (this.errorMessage) this.errorMessage.textContent = this.toolResultError(error).message
  }

  failedToolResult(result) {
    if (result == null || typeof result !== "object") return false
    if (result.isError === true) return true
    if (result.ok === false) return true
    return typeof result.error === "string" && result.error !== ""
  }

  toolResultError(result) {
    if (result instanceof Error) return result
    if (result && typeof result.message === "string" && result.message) return new Error(result.message)
    if (result && typeof result.error === "string" && result.error) return new Error(result.error)
    return new Error(this.saveFailedMessage())
  }

  showLoadingIfWaiting() {
    const waiting = this.mcpValue && !this.listsLoaded && this.rowItems().length === 0
    if (this.loadingMessage) this.loadingMessage.hidden = !waiting
    if (waiting && this.emptyMessage) this.emptyMessage.hidden = true
  }

  watchFormError() {
    this.boundFormError = (event) => this.onFormError(event)
    document.addEventListener("mcp-ui:form-error", this.boundFormError)
  }

  unwatchFormError() {
    if (!this.boundFormError) return
    document.removeEventListener("mcp-ui:form-error", this.boundFormError)
  }

  onFormError(event) {
    const pending = this.inflightToggle
    if (!pending) return
    this.inflightToggle = null
    this.rollbackToggle(pending.item, pending.checked, event?.detail || event)
  }

  membershipForms() {
    return [...this.element.querySelectorAll("form[id^='add-to-list-']")].filter((form) => {
      return !form.closest("template") && form !== this.createForm
    })
  }
}
