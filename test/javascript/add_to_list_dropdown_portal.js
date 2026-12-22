const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

const flatpackRoot = process.env.FLATPACK_ROOT
const controllerPath = process.env.ADD_TO_LIST_CONTROLLER
const mcpUiBoot = process.env.MCP_UI_BOOT
if (!flatpackRoot || !controllerPath || !mcpUiBoot) {
  throw new Error("FLATPACK_ROOT, ADD_TO_LIST_CONTROLLER, and MCP_UI_BOOT must be set")
}

function loadDropdownController(globals) {
  const root = path.join(flatpackRoot, "app", "javascript", "flat_pack")
  const helper = (name) => fs.readFileSync(path.join(root, name), "utf8").replaceAll("export function ", "function ")
  const focusTrap = fs.readFileSync(path.join(root, "focus_trap.js"), "utf8")
    .replaceAll("export function ", "function ")
    .replaceAll("export const ", "const ")
  const source = fs.readFileSync(path.join(root, "controllers", "button_dropdown_controller.js"), "utf8")
    .replace('import { Controller } from "@hotwired/stimulus"', "class Controller {}")
    .replace(
      'import { prefersReducedMotion, motionDuration, motionTransition } from "controllers/flat_pack/reduced_motion"',
      `function prefersReducedMotion() { return false }
       function motionDuration() { return 0 }
       function motionTransition() { return "none" }`
    )
    .replace('import { onClickOutside } from "flat_pack/click_outside"\n', "")
    .replace('import { focusableElements } from "flat_pack/focus_trap"\n', "")
    .replace(/import \{[^}]+\} from "flat_pack\/positioning"\n/, "")
    .replace("export default class extends Controller", "class ButtonDropdownController extends Controller")
    .replace(/^import .+\n/gm, "")

  const context = {
    module: { exports: {} },
    exports: {},
    window: globals.window,
    document: globals.document,
    getComputedStyle: globals.getComputedStyle,
    requestAnimationFrame: globals.requestAnimationFrame || ((fn) => fn()),
    setTimeout: (...args) => globals.window.setTimeout(...args),
    MutationObserver: globals.MutationObserver
  }
  vm.runInNewContext(
    `${focusTrap}\n${helper("click_outside.js")}\n${helper("positioning.js")}\n${source}\nmodule.exports = ButtonDropdownController\n`,
    context,
    { filename: "button_dropdown_controller.js" }
  )
  return context.module.exports
}

function loadAddToListController() {
  const source = fs.readFileSync(controllerPath, "utf8")
    .replace(/^import .+\n+/, "")
    .replace(
      "export default class extends Controller",
      "class Controller {}\nclass AddToListController extends Controller"
    )
  const context = {
    module: { exports: {} },
    window: globalThis.window,
    document: globalThis.document,
    MutationObserver: globalThis.MutationObserver,
    console,
    crypto: { randomUUID: () => "test-key" }
  }
  vm.runInNewContext(`${source}\nmodule.exports = AddToListController\n`, context, { filename: "add_to_list_controller.js" })
  return context.module.exports
}

class MutationObserver {
  constructor(callback) {
    this.callback = callback
    this.target = null
    this.filter = null
  }

  observe(target, options) {
    this.target = target
    this.filter = options?.attributeFilter || null
    target.observers = target.observers || []
    target.observers.push(this)
  }

  disconnect() {
    if (!this.target?.observers) return
    this.target.observers = this.target.observers.filter((observer) => observer !== this)
  }
}

class Node {
  constructor(tag, nodeType = 1) {
    this.tagName = tag ? String(tag).toUpperCase() : undefined
    this.nodeType = nodeType
    this.attrs = {}
    this.children = []
    this.parentNode = null
    this._text = ""
    this._hidden = false
    this.disabled = false
    this.dataset = {}
    this.listeners = {}
    this.observers = []
    this.style = {}
    this.offsetWidth = 180
    this.offsetHeight = 80
    this.classList = {
      tokens: new Set(),
      contains: (name) => this.classList.tokens.has(name),
      add: (name) => this.classList.tokens.add(name),
      remove: (name) => this.classList.tokens.delete(name),
      toggle: (name, force) => {
        if (force === false) this.classList.tokens.delete(name)
        else if (force === true) this.classList.tokens.add(name)
        else if (this.classList.tokens.has(name)) this.classList.tokens.delete(name)
        else this.classList.tokens.add(name)
      }
    }
  }

  get parentElement() {
    return this.parentNode && this.parentNode.nodeType === 1 ? this.parentNode : null
  }

  get nextSibling() {
    if (!this.parentNode) return null
    const index = this.parentNode.children.indexOf(this)
    return index === -1 ? null : this.parentNode.children[index + 1] || null
  }

  get textContent() {
    if (this.nodeType === 3) return this._text
    if (this.children.length) return this.children.map((child) => child.textContent).join("")
    return this._text
  }

  set textContent(value) {
    this.children = []
    this._text = value == null ? "" : String(value)
  }

  get hidden() { return this._hidden }
  set hidden(value) {
    this._hidden = Boolean(value)
    if (this._hidden) this.attrs.hidden = ""
    else delete this.attrs.hidden
  }

  get id() { return this.attrs.id }
  set id(value) { this.attrs.id = value }

  getBoundingClientRect() {
    return { top: 40, right: 80, bottom: 80, left: 40, width: 40, height: 40 }
  }

  getAttribute(name) {
    return Object.prototype.hasOwnProperty.call(this.attrs, name) ? this.attrs[name] : null
  }

  setAttribute(name, value) {
    const next = String(value)
    const previous = this.attrs[name]
    this.attrs[name] = next
    if (name === "hidden") this._hidden = true
    if (name === "class") this.classList.tokens = new Set(next.split(/\s+/).filter(Boolean))
    if (name.startsWith("data-")) {
      const key = name.slice(5).replace(/-([a-z])/g, (_, letter) => letter.toUpperCase())
      this.dataset[key] = next
    }
    if (previous === next) return
    ;(this.observers || []).forEach((observer) => {
      if (observer.filter && !observer.filter.includes(name)) return
      observer.callback([{ type: "attributes", attributeName: name, target: this }])
    })
  }

  removeAttribute(name) {
    delete this.attrs[name]
    if (name === "hidden") this._hidden = false
  }

  hasAttribute(name) {
    return Object.prototype.hasOwnProperty.call(this.attrs, name)
  }

  appendChild(child) {
    detach(child)
    child.parentNode = this
    this.children.push(child)
    return child
  }

  append(...nodes) {
    nodes.forEach((node) => this.appendChild(node))
  }

  removeChild(child) {
    const active = globalThis.document?.activeElement === child
    this.children = this.children.filter((node) => node !== child)
    child.parentNode = null
    if (active) blurRemoved(child, this)
    return child
  }

  insertBefore(child, ref) {
    detach(child)
    child.parentNode = this
    const index = this.children.indexOf(ref)
    if (index === -1) this.children.push(child)
    else this.children.splice(index, 0, child)
    return child
  }

  remove() {
    this.parentNode?.removeChild(this)
  }

  cloneNode(deep) {
    const copy = new Node(this.tagName, this.nodeType)
    copy.attrs = { ...this.attrs }
    copy._text = this._text
    copy._hidden = this._hidden
    copy.disabled = this.disabled
    copy.dataset = { ...this.dataset }
    copy.classList.tokens = new Set(this.classList.tokens)
    if (this.content) copy.content = this.content.cloneNode(true)
    if (deep) this.children.forEach((node) => copy.appendChild(node.cloneNode(true)))
    return copy
  }

  matches(selector) { return matchSelector(this, selector) }

  querySelector(selector) {
    const found = []
    collect(this, selector, found, true)
    return found[0] || null
  }

  querySelectorAll(selector) {
    const found = []
    collect(this, selector, found, false)
    return found
  }

  closest(selector) {
    let node = this
    while (node && node.nodeType === 1) {
      if (matchSelector(node, selector)) return node
      node = node.parentNode
    }
    return null
  }

  contains(node) {
    let current = node
    while (current) {
      if (current === this) return true
      current = current.parentNode
    }
    return false
  }

  addEventListener(type, fn, _options) {
    this.listeners[type] = this.listeners[type] || []
    this.listeners[type].push(fn)
  }

  removeEventListener(type, fn) {
    this.listeners[type] = (this.listeners[type] || []).filter((listener) => listener !== fn)
  }

  dispatchEvent(event) {
    event.target = event.target || this
    ;(this.listeners[event.type] || []).forEach((fn) => fn(event))
    if (event.bubbles && this.parentNode) this.parentNode.dispatchEvent(event)
    return true
  }

  focus() {
    if (globalThis.document) globalThis.document.activeElement = this
  }
}

function detach(node) {
  if (!node.parentNode) return
  node.parentNode.children = node.parentNode.children.filter((child) => child !== node)
  node.parentNode = null
}

function blurRemoved(node, parent) {
  const doc = globalThis.document
  if (doc) doc.activeElement = doc.body
  const event = { type: "focusout", target: node, relatedTarget: null, bubbles: true }
  parent?.dispatchEvent(event)
}

function collect(node, selector, found, first) {
  for (const child of node.children) {
    if (child.nodeType === 1 && matchSelector(child, selector)) {
      found.push(child)
      if (first) return
    }
    collect(child, selector, found, first)
    if (first && found.length) return
  }
}

function matchSelector(node, selector) {
  if (selector.includes(",")) {
    return selector.split(",").some((part) => matchSelector(node, part.trim()))
  }
  if (selector.startsWith("#")) return node.attrs.id === selector.slice(1)
  if (selector === "button:not([disabled])") {
    return node.tagName === "BUTTON" && !node.disabled && !node.hasAttribute("disabled")
  }
  if (!selector.includes("[")) return node.tagName === selector.toUpperCase()
  const parts = selector.split("]").filter(Boolean).map((part) => part.replace(/^\[/, ""))
  return parts.every((part) => {
    const match = part.match(/^([^=]+)(?:=['"]([^'"]*)['"])?/)
    if (!match) return false
    const name = match[1]
    if (name.startsWith("data-") && node.dataset) {
      const key = name.slice(5).replace(/-([a-z])/g, (_, letter) => letter.toUpperCase())
      if (Object.prototype.hasOwnProperty.call(node.dataset, key)) {
        if (match[2] === undefined) return true
        return String(node.dataset[key]) === match[2]
      }
    }
    const value = node.getAttribute(name)
    if (value == null) return false
    if (match[2] === undefined) return true
    return value === match[2]
  })
}

function el(tag, attrs = {}, children = []) {
  const node = new Node(tag)
  Object.entries(attrs).forEach(([name, value]) => {
    if (name === "hidden") node.hidden = true
    else if (name === "class") {
      node.setAttribute("class", value)
      String(value).split(/\s+/).filter(Boolean).forEach((token) => node.classList.add(token))
    } else node.setAttribute(name, value)
  })
  children.forEach((child) => node.appendChild(typeof child === "string" ? text(child) : child))
  return node
}

function text(value) {
  const node = new Node(null, 3)
  node._text = value
  return node
}

function templateWith(button) {
  const form = el("form", { id: "add-to-list-new-row", class: "hidden" })
  const cloneButton = button.cloneNode(true)
  const template = el("template", { "data-recording-studio-lists--add-to-list-target": "row" })
  template.content = el("fragment", {}, [form.cloneNode(true), cloneButton])
  template.content.nodeType = 11
  return template
}

function lockedTemplate() {
  const button = el("button", {
    "data-flat-pack-dropdown-item": "",
    "data-flat-pack-dropdown-keep-open": "",
    disabled: "",
    class: "opacity-50 cursor-not-allowed"
  }, [
    el("svg", { "data-recording-studio-lists--add-to-list-target": "check", hidden: "" }),
    el("span", {}, ["Name"])
  ])
  button.disabled = true
  const template = el("template", { "data-recording-studio-lists--add-to-list-target": "locked" })
  template.content = el("fragment", {}, [button.cloneNode(true)])
  template.content.nodeType = 11
  return template
}

function previewRow(listId, name, { contains = false } = {}) {
  const check = el("svg", { "data-recording-studio-lists--add-to-list-target": "check" })
  if (!contains) {
    check.setAttribute("hidden", "")
    check.hidden = true
  }
  const button = el("button", {
    "data-flat-pack-dropdown-item": "",
    "data-flat-pack-dropdown-keep-open": ""
  }, [check, el("span", {}, [name])])
  button.dataset.listId = listId
  return button
}

function card(id, recordingId) {
  const check = el("svg", { "data-recording-studio-lists--add-to-list-target": "check" })
  const rowButton = el("button", {
    "data-flat-pack-dropdown-item": "",
    "data-flat-pack-dropdown-keep-open": "",
    form: "add-to-list-new-row"
  }, [
    check,
    el("span", {}, ["Name"])
  ])
  const outline = el("svg", { "data-recording-studio-lists-trigger": "outline", fill: "none" })
  const solid = el("svg", { "data-recording-studio-lists-trigger": "solid", fill: "currentColor", hidden: "" })
  const trigger = el("button", {
    "aria-expanded": "false",
    "data-flat-pack--button-dropdown-target": "trigger",
    "data-action": "click->flat-pack--button-dropdown#toggle"
  }, [outline, solid])
  const loading = el("div", { "data-recording-studio-lists--add-to-list-target": "loading", hidden: "" })
  const empty = el("div", { "data-recording-studio-lists--add-to-list-target": "empty", hidden: "" })
  const divider = el("div", { "data-recording-studio-lists--add-to-list-target": "divider" })
  const reveal = el("button", { "data-recording-studio-lists--add-to-list-target": "reveal", "data-flat-pack-dropdown-item": "" }, ["List"])
  const name = el("input", { "data-recording-studio-lists--add-to-list-target": "name" })
  const error = el("p", { "data-recording-studio-lists--add-to-list-target": "error" })
  const create = el("form", { "data-recording-studio-lists--add-to-list-target": "create" }, [name, error])
  const panel = el("div", { "data-recording-studio-lists--add-to-list-target": "create-panel", hidden: "" }, [create])
  const menu = el("div", {
    id,
    class: "hidden opacity-0 scale-95",
    "data-recording-studio-lists--add-to-list-target": "menu",
    "data-flat-pack--button-dropdown-target": "menu",
    "data-mcp-skip": "",
    role: "dialog"
  }, [loading, empty, divider, reveal, panel])
  const dropdown = el("div", { "data-controller": "flat-pack--button-dropdown" }, [trigger, menu])
  const root = el("div", {
    "data-controller": "recording-studio-lists--add-to-list",
    "data-mcp-skip": "",
    "data-recording-studio-lists--add-to-list-mcp-value": "true",
    "data-recording-studio-lists--add-to-list-recording-id-value": recordingId,
    "data-recording-studio-lists--add-to-list-menu-id-value": id
  }, [dropdown, templateWith(rowButton), lockedTemplate()])
  return { root, dropdown, trigger, menu, recordingId }
}

function clickEvent(target) {
  return {
    target: target || null,
    prevented: false,
    preventDefault() { this.prevented = true },
    stopPropagation() {}
  }
}

function loadMcpBoot(globals) {
  const source = fs.readFileSync(mcpUiBoot, "utf8")
  vm.runInNewContext(source, {
    window: globals.window,
    document: globals.document,
    CustomEvent: class CustomEvent {
      constructor(type) { this.type = type }
    }
  }, { filename: "boot.js" })
}

async function main() {
  const body = el("body")
  const first = card("add-to-list-menu-1", "rec-a")
  const second = card("add-to-list-menu-2", "rec-b")
  body.appendChild(first.root)
  body.appendChild(second.root)

  const documentStub = {
    body,
    documentElement: el("html"),
    readyState: "complete",
    activeElement: body,
    listeners: {},
    addEventListener(type, fn) {
      this.listeners[type] = this.listeners[type] || []
      this.listeners[type].push(fn)
    },
    removeEventListener(type, fn) {
      this.listeners[type] = (this.listeners[type] || []).filter((listener) => listener !== fn)
    },
    dispatchEvent(event) {
      ;(this.listeners[event.type] || []).forEach((fn) => fn(event))
    },
    querySelectorAll() { return [] },
    getElementById(id) {
      const walk = (node) => {
        if (node.attrs?.id === id) return node
        for (const child of node.children || []) {
          const found = walk(child)
          if (found) return found
        }
        return null
      }
      return walk(body)
    },
    createElement(tag) { return el(tag) }
  }
  const windowStub = {
    innerWidth: 800,
    innerHeight: 600,
    setTimeout(fn) { fn(); return 0 },
    clearTimeout() {},
    addEventListener() {},
    removeEventListener() {}
  }
  globalThis.document = documentStub
  globalThis.window = windowStub
  globalThis.MutationObserver = MutationObserver
  globalThis.requestAnimationFrame = (fn) => fn()
  globalThis.getComputedStyle = () => ({ getPropertyValue() { return "8px" } })

  const lists = {
    "rec-a": [{ id: "list-a", name: "Alpha shelf", contains: false, editable: true }],
    "rec-b": [{ id: "list-b", name: "Bravo shelf", contains: false, editable: true }],
    "rec-stay": [{ id: "list-stay", name: "Stay shelf", contains: true, editable: true }],
    "rec-add": [{ id: "list-add", name: "Add shelf", contains: false, editable: true }],
    "rec-pre": [{ id: "list-pre", name: "Preloaded shelf", contains: true, editable: true }],
    "rec-opt": [{ id: "list-opt", name: "Optimistic shelf", contains: false, editable: true }]
  }
  const calls = []
  const holds = {}
  globalThis.window.mcpUI = {
    data() { return { id: "rec-a" } },
    onData() {},
    start() { return Promise.resolve() },
    async callTool(alias, payload) {
      calls.push({ alias, payload })
      if (alias === "add_to_list") {
        if (holds.add) await holds.add.promise
        const rows = lists[payload.recording_id] || []
        lists[payload.recording_id] = rows.map((row) => (
          row.id === payload.id ? { ...row, contains: true } : row
        ))
        return { contains: true }
      }
      if (alias !== "list_lists") throw new Error(`unexpected ${alias}`)
      if (holds.list) await holds.list.promise
      return { records: lists[payload.recording_id] }
    }
  }
  loadMcpBoot({ window: windowStub, document: documentStub })

  body.appendChild(first.menu)
  body.appendChild(second.menu)
  if (first.root.contains(first.menu)) throw new Error("first menu should already be portaled")
  if (second.root.contains(second.menu)) throw new Error("second menu should already be portaled")
  if (documentStub.getElementById("add-to-list-menu-1") !== first.menu) throw new Error("getElementById missed first menu")

  const AddToListController = loadAddToListController()
  const ButtonDropdownController = loadDropdownController({
    window: windowStub,
    document: documentStub,
    getComputedStyle: globalThis.getComputedStyle,
    MutationObserver,
    requestAnimationFrame: globalThis.requestAnimationFrame
  })

  function bindAddToList(card) {
    const add = new AddToListController()
    add.element = card.root
    add.mcpValue = true
    add.recordingIdValue = card.recordingId
    add.menuIdValue = card.menu.id
    card.dropdown._addToList = add
    add.rowTarget = card.root.querySelector("[data-recording-studio-lists--add-to-list-target='row']")
    add.lockedTarget = card.root.querySelector("[data-recording-studio-lists--add-to-list-target='locked']")
    add.connect()
    if (add.menu !== card.menu) throw new Error(`${card.recordingId} bound the wrong menu`)
    if (add.hasMenuTarget) throw new Error("must not use a Stimulus menu target")
    return add
  }

  function bindDropdown(card, { menuAlreadyInBody }) {
    const dropdown = new ButtonDropdownController()
    dropdown.element = card.dropdown
    dropdown.menuTarget = card.menu
    dropdown.triggerTarget = card.trigger
    dropdown.placementValue = "bottom_right"
    dropdown.hasChevronTarget = false
    dropdown.hasMaxHeightValue = false
    dropdown.hasTriggerStateTarget = false
    dropdown.connect()
    card.dropdown._dropdown = dropdown
    if (menuAlreadyInBody && card.menu.parentElement !== body) {
      throw new Error("expected the panel to stay on document.body before open")
    }
    return dropdown
  }

  async function flush() {
    for (let i = 0; i < 15; i += 1) await Promise.resolve()
  }

  const mover = card("add-to-list-menu-mover", "rec-move")
  body.appendChild(mover.root)
  const movingDropdown = bindDropdown(mover, { menuAlreadyInBody: false })
  if (mover.menu.parentElement === body) throw new Error("panel should start inside the dropdown")
  movingDropdown.toggle(clickEvent(mover.trigger))
  if (mover.menu.parentElement !== body) throw new Error("FlatPack open() did not move the panel to document.body")

  first.recordingId = "$record.id"
  bindAddToList(first)
  bindAddToList(second)
  bindDropdown(first, { menuAlreadyInBody: true })
  bindDropdown(second, { menuAlreadyInBody: true })
  await flush()
  if (JSON.stringify(calls.map((call) => [call.alias, call.payload.recording_id])) !== JSON.stringify([
    ["list_lists", "rec-a"],
    ["list_lists", "rec-b"]
  ])) {
    throw new Error(`connect preload: ${JSON.stringify(calls)}`)
  }

  function clickHeart(card) {
    const action = card.trigger.getAttribute("data-action") || ""
    if (!action.includes("click->flat-pack--button-dropdown#toggle")) {
      throw new Error("heart is missing FlatPack toggle action")
    }
    card.dropdown._dropdown.toggle(clickEvent(card.trigger))
    const bootEvent = clickEvent(card.trigger)
    ;(documentStub.listeners.click || []).forEach((fn) => fn(bootEvent))
    if (bootEvent.prevented) throw new Error("MCP skip must not preventDefault on the heart")
  }

  clickHeart(first)
  await flush()
  if (first.menu.parentElement !== body) throw new Error("FlatPack did not keep the first panel on document.body")
  if (first.menu.classList.contains("hidden")) throw new Error("first heart did not open its menu")
  if (!second.menu.classList.contains("hidden")) throw new Error("first heart opened the second menu")
  if (!first.menu.textContent.includes("Alpha shelf")) throw new Error("first menu missing its lists")
  if (first.menu.textContent.includes("Bravo shelf")) throw new Error("first menu received the second card's lists")
  if (second.menu.textContent.includes("Alpha shelf")) throw new Error("second menu received the first card's lists")
  if (JSON.stringify(calls.map((call) => [call.alias, call.payload.recording_id])) !== JSON.stringify([
    ["list_lists", "rec-a"],
    ["list_lists", "rec-b"],
    ["list_lists", "rec-a"]
  ])) {
    throw new Error(`open calls: ${JSON.stringify(calls)}`)
  }

  clickHeart(second)
  await flush()
  if (second.menu.parentElement !== body) throw new Error("FlatPack did not keep the second panel on document.body")
  if (second.menu.classList.contains("hidden")) throw new Error("second heart did not open its menu")
  if (!second.menu.textContent.includes("Bravo shelf")) throw new Error("second menu missing its lists")
  if (second.menu.textContent.includes("Alpha shelf")) throw new Error("second menu received the first card's lists")
  if (JSON.stringify(calls.map((call) => call.payload.recording_id)) !== JSON.stringify([
    "rec-a", "rec-b", "rec-a", "rec-b"
  ])) {
    throw new Error(`two-card calls: ${JSON.stringify(calls)}`)
  }

  function listRow(menu, name) {
    return [...menu.querySelectorAll("[data-flat-pack-dropdown-item]")].find((item) => {
      return item.textContent.includes(name)
    })
  }

  function assertMenuOpen(card, label) {
    if (card.trigger.getAttribute("aria-expanded") !== "true") {
      throw new Error(`${label}: aria-expanded is ${card.trigger.getAttribute("aria-expanded")}`)
    }
    if (card.menu.classList.contains("hidden")) throw new Error(`${label}: panel hidden`)
    if (card.dropdown._dropdown.isOpen !== true) throw new Error(`${label}: dropdown closed`)
  }

  function assertRowState(item, { checked, enabled }) {
    if (!item) throw new Error("missing list row")
    if (Boolean(item.disabled) === enabled) throw new Error(`row enabled=${!item.disabled}`)
    if ((item.getAttribute("form") || "") === "" && enabled) throw new Error("editable row missing form")
    const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
    if (checked && mark?.hasAttribute("hidden")) throw new Error("row should be checked")
    if (!checked && !mark?.hasAttribute("hidden")) throw new Error("row should not be checked")
  }

  const staying = card("add-to-list-menu-stay", "rec-stay")
  staying.menu.insertBefore(previewRow("list-stay", "Stay shelf"), staying.menu.children[0])
  body.appendChild(staying.root)
  body.appendChild(staying.menu)
  bindAddToList(staying)
  bindDropdown(staying, { menuAlreadyInBody: true })
  clickHeart(staying)
  const focusedStay = listRow(staying.menu, "Stay shelf")
  focusedStay.focus()
  await flush()
  assertMenuOpen(staying, "after list_lists refresh")
  const stayRow = listRow(staying.menu, "Stay shelf")
  if (stayRow !== focusedStay) throw new Error("refresh replaced the focused list row")
  assertRowState(stayRow, { checked: true, enabled: true })
  if (documentStub.activeElement !== stayRow) throw new Error("refresh dropped focus")

  const adding = card("add-to-list-menu-add", "rec-add")
  adding.menu.insertBefore(previewRow("list-add", "Add shelf"), adding.menu.children[0])
  body.appendChild(adding.root)
  body.appendChild(adding.menu)
  bindAddToList(adding)
  bindDropdown(adding, { menuAlreadyInBody: true })
  clickHeart(adding)
  await flush()
  assertMenuOpen(adding, "add card after open refresh")
  const addRow = listRow(adding.menu, "Add shelf")
  addRow.focus()
  const addClick = clickEvent(addRow)
  adding.dropdown._addToList.onMenuClick(addClick)
  await flush()
  assertMenuOpen(adding, "after add_to_list refresh")
  assertRowState(listRow(adding.menu, "Add shelf"), { checked: true, enabled: true })
  if (documentStub.activeElement !== addRow) throw new Error("add refresh dropped focus")
  if (!calls.some((call) => call.alias === "add_to_list" && call.payload.id === "list-add")) {
    throw new Error(`add was not called: ${JSON.stringify(calls)}`)
  }

  function hold() {
    let release
    const promise = new Promise((resolve) => { release = resolve })
    return { promise, release }
  }

  holds.list = hold()
  const previousData = windowStub.mcpUI.data
  windowStub.mcpUI.data = () => ({
    id: "rec-pre",
    lists: lists["rec-pre"]
  })
  const preloaded = card("add-to-list-menu-pre", "rec-pre")
  body.appendChild(preloaded.root)
  body.appendChild(preloaded.menu)
  bindAddToList(preloaded)
  bindDropdown(preloaded, { menuAlreadyInBody: true })
  await flush()
  clickHeart(preloaded)
  await flush()
  assertMenuOpen(preloaded, "preloaded open before list_lists")
  const preRow = listRow(preloaded.menu, "Preloaded shelf")
  assertRowState(preRow, { checked: true, enabled: true })
  holds.list.release()
  holds.list = null
  windowStub.mcpUI.data = previousData
  await flush()
  assertMenuOpen(preloaded, "preloaded still open after list_lists")

  holds.add = hold()
  const optimistic = card("add-to-list-menu-opt", "rec-opt")
  body.appendChild(optimistic.root)
  body.appendChild(optimistic.menu)
  bindAddToList(optimistic)
  bindDropdown(optimistic, { menuAlreadyInBody: true })
  clickHeart(optimistic)
  await flush()
  assertMenuOpen(optimistic, "optimistic before toggle")
  const optRow = listRow(optimistic.menu, "Optimistic shelf")
  assertRowState(optRow, { checked: false, enabled: true })
  optRow.focus()
  const optClick = clickEvent(optRow)
  const optDone = optimistic.dropdown._addToList.onMenuClick(optClick)
  await flush()
  assertMenuOpen(optimistic, "optimistic while add is in flight")
  assertRowState(optRow, { checked: true, enabled: false })
  holds.add.release()
  holds.add = null
  await optDone
  await flush()
  assertMenuOpen(optimistic, "optimistic after add")
  assertRowState(listRow(optimistic.menu, "Optimistic shelf"), { checked: true, enabled: true })

  console.log("ok")
}

main().catch((error) => {
  console.error(error.stack || error)
  process.exit(1)
})
