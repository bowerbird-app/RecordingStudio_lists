# frozen_string_literal: true

require "open3"

require_relative "test_helper"

class AddToListCardTest < Minitest::Test
  CONTROLLER = File.expand_path(
    "../app/javascript/recording_studio_lists/controllers/add_to_list_controller.js",
    __dir__
  )

  def test_card_add_calls_add_then_list_lists
    assert_script("add")
  end

  def test_card_pressed_row_calls_remove_from_list
    assert_script("remove")
  end

  def test_card_create_adds_the_recording_then_reloads_lists
    assert_script("create")
  end

  def test_card_create_keeps_the_list_when_add_fails
    assert_script("createaddfail")
  end

  def test_card_rejection_shows_message_in_error_line
    assert_script("reject")
  end

  def test_card_waits_for_ready_when_mcp_ui_is_absent
    assert_script("ready")
  end

  def test_card_row_text_uses_text_content
    assert_script("text")
  end

  def test_card_uneditable_row_is_disabled_and_calls_nothing
    assert_script("viewonly")
  end

  def test_card_trigger_fills_after_add_and_clears_after_remove
    assert_script("heart")
  end

  def test_two_cards_each_keep_their_own_menu
    assert_script("ownmenu")
  end

  def test_card_preloads_lists_on_connect_and_refreshes_on_open
    assert_script("open")
  end

  def test_card_flips_the_check_before_add_resolves
    assert_script("optimistic")
  end

  def test_card_rolls_back_the_check_when_add_rejects
    assert_script("rollback")
  end

  def test_card_rolls_back_the_check_on_an_error_result
    assert_script("errorresult")
  end

  def test_card_rolls_back_the_check_on_form_error
    assert_script("formerror")
  end

  def test_card_paints_preloaded_lists_before_list_lists_resolves
    assert_script("preload")
  end

  def test_card_shows_loading_instead_of_empty_while_the_first_fetch_is_pending
    assert_script("loading")
  end

  def test_card_unchecks_when_list_lists_does_not_confirm_add
    assert_script("addmiss")
  end

  def test_card_clears_a_stale_check_on_the_same_list_lists_payload
    assert_script("stale")
  end

  def test_card_check_follows_boolean_contains_only
    assert_script("strict")
  end

  def test_card_uses_list_recording_id_when_present
    assert_script("listedid")
  end

  def test_card_falls_back_to_id_when_list_recording_id_is_missing_or_empty
    assert_script("fallbackid")
  end

  def test_card_list_add_and_remove_send_the_same_recording_id
    assert_script("sharedid")
  end

  private

  def assert_script(scenario)
    source = File.read(CONTROLLER)
    source = source.sub(/\Aimport .+\n+/, "")
    source = source.sub(
      "export default class extends Controller",
      "class Controller {}\nclass AddToListController extends Controller"
    )

    output, status = Open3.capture2e(
      "node",
      "--input-type=module",
      "--eval",
      "#{source}\n#{HARNESS}\nawait run(#{scenario.inspect})\n"
    )

    assert status.success?, output
    assert_equal "ok", output.strip
  end

  HARNESS = <<~'JS'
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
        this.        classList = {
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

      get value() { return this.attrs.value || this._value || "" }
      set value(next) { this._value = next }

      get id() { return this.attrs.id }
      set id(value) { this.attrs.id = value }

      getAttribute(name) {
        if (name === "form") return this.attrs.form
        return Object.prototype.hasOwnProperty.call(this.attrs, name) ? this.attrs[name] : null
      }

      setAttribute(name, value) {
        this.attrs[name] = String(value)
        if (name === "hidden") this._hidden = true
        if (name === "class") this.classList.tokens = new Set(String(value).split(/\s+/).filter(Boolean))
        if (name.startsWith("data-")) {
          const key = name.slice(5).replace(/-([a-z])/g, (_, letter) => letter.toUpperCase())
          this.dataset[key] = String(value)
        }
      }

      removeAttribute(name) {
        delete this.attrs[name]
        if (name === "hidden") this._hidden = false
        if (name.startsWith("data-")) {
          const key = name.slice(5).replace(/-([a-z])/g, (_, letter) => letter.toUpperCase())
          delete this.dataset[key]
        }
      }

      hasAttribute(name) {
        return Object.prototype.hasOwnProperty.call(this.attrs, name)
      }

      appendChild(child) {
        if (typeof child === "string") child = text(child)
        if (child.parentNode) child.parentNode.removeChild(child)
        child.parentNode = this
        this.children.push(child)
        return child
      }

      append(...nodes) { nodes.forEach((node) => this.appendChild(node)) }

      removeChild(child) {
        this.children = this.children.filter((node) => node !== child)
        child.parentNode = null
        return child
      }

      insertBefore(child, ref) {
        if (child.parentNode) child.parentNode.removeChild(child)
        child.parentNode = this
        const index = this.children.indexOf(ref)
        if (index === -1) this.children.push(child)
        else this.children.splice(index, 0, child)
        return child
      }

      prepend(child) {
        if (child.parentNode) child.parentNode.removeChild(child)
        child.parentNode = this
        this.children.unshift(child)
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
        if (deep) this.children.forEach((child) => copy.appendChild(child.cloneNode(true)))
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

      addEventListener(type, fn) {
        this.listeners[type] = this.listeners[type] || []
        this.listeners[type].push(fn)
      }

      removeEventListener(type, fn) {
        this.listeners[type] = (this.listeners[type] || []).filter((listener) => listener !== fn)
      }

      dispatchEvent(event) {
        event.target = event.target || this
        ;(this.listeners[event.type] || []).forEach((listener) => listener(event))
        return true
      }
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
      const parts = selector.split("]").filter(Boolean).map((part) => part.replace(/^\[/, ""))
      if (selector.includes("[") === false) {
        return node.tagName === selector.toUpperCase()
      }
      return parts.every((part) => {
        const match = part.match(/^([^=]+)(?:=['"]([^'"]*)['"])?/)
        if (!match) return false
        const value = node.getAttribute(match[1])
        if (value == null) return false
        if (match[2] === undefined) return true
        return value === match[2]
      })
    }

    function el(tag, attrs = {}, children = []) {
      const node = new Node(tag)
      Object.entries(attrs).forEach(([name, value]) => {
        if (name === "hidden") node.hidden = true
        else node.setAttribute(name, value)
      })
      children.forEach((child) => node.appendChild(typeof child === "string" ? text(child) : child))
      return node
    }

    function text(value) {
      const node = new Node(null, 3)
      node._text = value
      return node
    }

    function eventStub() {
      return { preventDefault() {}, stopPropagation() {}, target: null }
    }

    async function flush() {
      await new Promise((resolve) => setTimeout(resolve, 0))
    }

    function mount() {
      const check = el("svg", { "data-recording-studio-lists--add-to-list-target": "check" })
      const label = el("span", {}, ["Name"])
      const button = el("button", { "data-flat-pack-dropdown-item": "", form: "add-to-list-new-row" }, [check, label])
      const form = el("form", { id: "add-to-list-new-row", class: "hidden" })
      const template = el("template", { "data-recording-studio-lists--add-to-list-target": "row" }, [form, button])
      template.content = el("fragment", {}, [form.cloneNode(true), button.cloneNode(true)])
      template.content.nodeType = 11
      const lockedButton = el("button", {
        "data-flat-pack-dropdown-item": "",
        disabled: "",
        class: "opacity-50 cursor-not-allowed"
      }, [check.cloneNode(true), el("span", {}, ["Name"])])
      lockedButton.disabled = true
      const locked = el("template", { "data-recording-studio-lists--add-to-list-target": "locked" }, [lockedButton])
      locked.content = el("fragment", {}, [lockedButton.cloneNode(true)])
      locked.content.nodeType = 11
      const outline = el("svg", { "data-recording-studio-lists-trigger": "outline", fill: "none" })
      const solid = el("svg", { "data-recording-studio-lists-trigger": "solid", fill: "currentColor", hidden: "" })
      const trigger = el("button", {
        "aria-pressed": "false",
        "data-flat-pack--button-dropdown-target": "trigger"
      }, [outline, solid])

      const loading = el("div", { "data-recording-studio-lists--add-to-list-target": "loading", hidden: "" })
      const empty = el("div", { "data-recording-studio-lists--add-to-list-target": "empty", hidden: "" })
      const divider = el("div", { "data-recording-studio-lists--add-to-list-target": "divider" })
      const reveal = el("button", { "data-recording-studio-lists--add-to-list-target": "reveal", "data-flat-pack-dropdown-item": "" }, ["List"])
      const name = el("input", { "data-recording-studio-lists--add-to-list-target": "name" })
      const error = el("p", { "data-recording-studio-lists--add-to-list-target": "error" })
      const create = el("form", { "data-recording-studio-lists--add-to-list-target": "create" }, [name, error])
      create.dataset.blankName = "Name can't be blank."
      create.dataset.saveFailed = "That didn't save. Try again."
      const panel = el("div", { "data-recording-studio-lists--add-to-list-target": "create-panel", hidden: "" }, [create])
      menuCount += 1
      const menuId = `add-to-list-menu-${menuCount}`
      const menu = el("div", {
        id: menuId,
        "data-recording-studio-lists--add-to-list-target": "menu",
        "data-mcp-skip": ""
      }, [
        loading, empty, divider, reveal, panel
      ])
      const root = el("div", {
        "data-controller": "recording-studio-lists--add-to-list",
        "data-mcp-skip": "",
        "data-recording-studio-lists--add-to-list-mcp-value": "true",
        "data-recording-studio-lists--add-to-list-menu-id-value": menuId
      }, [trigger, menu, template, locked])

      const document = {
        body: el("body", {}, [root]),
        listeners: {},
        addEventListener(type, fn, options) {
          this.listeners[type] = this.listeners[type] || []
          this.listeners[type].push({ fn, options })
        },
        removeEventListener(type, fn) {
          this.listeners[type] = (this.listeners[type] || []).filter((entry) => entry.fn !== fn)
        },
        dispatchEvent(event) {
          ;(this.listeners[event.type] || []).forEach((entry) => entry.fn(event))
        },
        querySelector(selector) { return this.body.querySelector(selector) },
        querySelectorAll(selector) { return this.body.querySelectorAll(selector) },
        getElementById(id) {
          const walk = (node) => {
            if (node.attrs?.id === id) return node
            for (const child of node.children || []) {
              const found = walk(child)
              if (found) return found
            }
            return null
          }
          return walk(this.body)
        },
        createElement(tag) { return el(tag) }
      }

      globalThis.document = document
      globalThis.window = globalThis
      return { root, menu, template, locked, trigger, outline, solid, name, error, panel, create, empty, loading, divider, reveal }
    }

    function controllerFor(tree, mcp = true) {
      const controller = new AddToListController()
      controller.element = tree.root
      controller.mcpValue = mcp
      controller.rowTarget = tree.template
      controller.lockedTarget = tree.locked
      controller.menuIdValue = tree.menu.id
      controller.recordingIdValue = ""
      return controller
    }

    function fakeUi(records, { fail } = {}) {
      const calls = []
      let rows = records.map((row) => ({ ...row }))
      const mcpUI = {
        data() { return { id: "rec-1" } },
        async callTool(alias, payload, options) {
          calls.push({ alias, payload, options })
          if (fail) throw new Error(fail)
          if (alias === "list_lists") return { records: rows.map((row) => ({ ...row })) }
          if (alias === "add_to_list") {
            rows = rows.map((row) => row.id === payload.id ? { ...row, contains: true } : row)
            return { contains: true }
          }
          if (alias === "remove_from_list") {
            rows = rows.map((row) => row.id === payload.id ? { ...row, contains: false } : row)
            return { contains: false }
          }
          if (alias === "create_list") {
            rows = [...rows, { id: "list-new", name: payload.name, contains: false, editable: true }]
            return { id: "list-new", name: payload.name }
          }
          throw new Error(`Unknown action: ${alias}`)
        }
      }
      globalThis.mcpUI = mcpUI
      globalThis.window.mcpUI = mcpUI
      return calls
    }

    function aliases(calls) {
      return calls.map((call) => call.alias)
    }

    function assertHeart(tree, on) {
      if (tree.trigger.getAttribute("aria-pressed") !== String(on)) {
        throw new Error(`aria-pressed ${tree.trigger.getAttribute("aria-pressed")}`)
      }
      if (tree.outline.hasAttribute("hidden") !== on) throw new Error("outline heart")
      if (tree.solid.hasAttribute("hidden") === on) throw new Error("solid heart")
    }

    let menuCount = 0

    async function run(scenario) {
      const tree = mount()
      if (scenario === "ownmenu") {
        const first = mount()
        const second = mount()
        document.body = el("body", {}, [first.root, second.root])
        const left = controllerFor(first)
        const right = controllerFor(second)
        left.connect()
        right.connect()
        if (left.menu !== first.menu) throw new Error("first card bound the wrong menu")
        if (right.menu !== second.menu) throw new Error("second card bound the wrong menu")
        fakeUi([{ id: "list-1", name: "Launch coverage", contains: false, editable: true }])
        await left.onMenuOpen()
        await flush()
        if (!first.menu.textContent.includes("Launch coverage")) throw new Error("first menu missing row")
        if (second.menu.textContent.includes("Launch coverage")) throw new Error("second menu received the first card's rows")
        console.log("ok")
        return
      }

      if (scenario === "open") {
        const calls = fakeUi([{ id: "list-1", name: "Launch coverage", contains: false }])
        const controller = controllerFor(tree)
        controller.connect()
        await flush()
        if (JSON.stringify(aliases(calls)) !== JSON.stringify(["list_lists"])) {
          throw new Error(`loaded on connect: ${aliases(calls)}`)
        }
        await controller.onMenuOpen()
        await flush()
        if (JSON.stringify(aliases(calls)) !== JSON.stringify(["list_lists", "list_lists"])) {
          throw new Error(`refresh on open: ${aliases(calls)}`)
        }
        console.log("ok")
        return
      }

      if (scenario === "ready") {
        delete globalThis.mcpUI
        delete globalThis.window.mcpUI
        const controller = controllerFor(tree)
        controller.connect()
        await flush()
        const later = fakeUi([{ id: "list-1", name: "Launch coverage", contains: false }])
        document.dispatchEvent({ type: "mcp-ui:ready" })
        await flush()
        if (aliases(later)[0] !== "list_lists") throw new Error("list_lists after ready")
        await controller.onMenuOpen()
        await flush()
        if (JSON.stringify(aliases(later)) !== JSON.stringify(["list_lists", "list_lists"])) {
          throw new Error(`list_lists after ready and open: ${aliases(later)}`)
        }
        console.log("ok")
        return
      }

      if (scenario === "preload") {
        let finishList
        const preloaded = [{ id: "list-1", name: "Launch coverage", contains: true, editable: true }]
        const calls = fakeUi(preloaded)
        window.mcpUI.data = () => ({ id: "rec-1", lists: preloaded })
        window.mcpUI.callTool = async (alias, payload, options) => {
          calls.push({ alias, payload, options })
          if (alias !== "list_lists") throw new Error(`unexpected ${alias}`)
          await new Promise((resolve) => { finishList = resolve })
          return { records: preloaded }
        }
        const controller = controllerFor(tree)
        controller.connect()
        await flush()
        if (!tree.menu.textContent.includes("Launch coverage")) throw new Error("preloaded lists missing before fetch")
        const item = [...tree.menu.querySelectorAll("[data-flat-pack-dropdown-item]")].find((row) => {
          return row.textContent.includes("Launch coverage")
        })
        const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
        if (mark.hasAttribute("hidden")) throw new Error("preloaded contains true should be checked")
        if (!tree.empty.hidden) throw new Error("preloaded lists must not show the empty state")
        if (!tree.loading.hidden) throw new Error("preloaded lists must not show loading")
        finishList()
        await flush()
        console.log("ok")
        return
      }

      if (scenario === "listedid") {
        const calls = fakeUi([{ id: "list-1", name: "Launch coverage", contains: false, editable: true }])
        window.mcpUI.data = () => ({ id: "rec-1", list_recording_id: "rec-listed" })
        const controller = controllerFor(tree)
        controller.recordingIdValue = "$record.id"
        controller.connect()
        await flush()
        if (calls[0].payload.recording_id !== "rec-listed") {
          throw new Error(`list_lists used ${calls[0].payload.recording_id}`)
        }
        console.log("ok")
        return
      }

      if (scenario === "fallbackid") {
        const missing = fakeUi([{ id: "list-1", name: "Launch coverage", contains: false, editable: true }])
        window.mcpUI.data = () => ({ id: "rec-1" })
        const controller = controllerFor(tree)
        controller.recordingIdValue = "$record.id"
        controller.connect()
        await flush()
        if (missing[0].payload.recording_id !== "rec-1") {
          throw new Error(`missing list_recording_id used ${missing[0].payload.recording_id}`)
        }
        window.mcpUI.data = () => ({ id: "rec-1", list_recording_id: "" })
        await controller.refreshLists()
        if (missing[1].payload.recording_id !== "rec-1") {
          throw new Error(`empty list_recording_id used ${missing[1].payload.recording_id}`)
        }
        console.log("ok")
        return
      }

      if (scenario === "sharedid") {
        const calls = fakeUi([{ id: "list-1", name: "Launch coverage", contains: false, editable: true }])
        window.mcpUI.data = () => ({ id: "rec-1", list_recording_id: "rec-listed" })
        const controller = controllerFor(tree)
        controller.recordingIdValue = "$record.id"
        controller.connect()
        await controller.onMenuOpen()
        await flush()
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        item.dataset.listId = "list-1"
        await controller.toggle(eventStub(), item)
        await controller.toggle(eventStub(), item)
        const sent = calls.filter((call) => {
          return call.alias === "list_lists" || call.alias === "add_to_list" || call.alias === "remove_from_list"
        })
        if (!sent.some((call) => call.alias === "list_lists")) throw new Error("missing list_lists")
        if (!sent.some((call) => call.alias === "add_to_list")) throw new Error("missing add_to_list")
        if (!sent.some((call) => call.alias === "remove_from_list")) throw new Error("missing remove_from_list")
        const ids = [...new Set(sent.map((call) => call.payload.recording_id))]
        if (JSON.stringify(ids) !== JSON.stringify(["rec-listed"])) {
          throw new Error(`recording ids ${JSON.stringify(sent.map((call) => [call.alias, call.payload.recording_id]))}`)
        }
        console.log("ok")
        return
      }

      if (scenario === "loading") {
        let finishList
        const calls = fakeUi([])
        window.mcpUI.callTool = async (alias, payload, options) => {
          calls.push({ alias, payload, options })
          if (alias !== "list_lists") throw new Error(`unexpected ${alias}`)
          await new Promise((resolve) => { finishList = resolve })
          return { records: [] }
        }
        const controller = controllerFor(tree)
        controller.connect()
        await flush()
        if (tree.empty.hidden !== true) throw new Error("must not show no lists yet while loading")
        if (tree.loading.hidden) throw new Error("first fetch should show loading")
        finishList()
        await flush()
        if (tree.loading.hidden !== true) throw new Error("loading should hide after fetch")
        if (tree.empty.hidden) throw new Error("empty lists should show after fetch")
        console.log("ok")
        return
      }

      const records = scenario === "viewonly"
        ? [
            { id: "list-1", name: "Launch coverage", contains: true, editable: true },
            { id: "list-2", name: "View only", contains: true, editable: false }
          ]
        : [{ id: "list-1", name: "Launch coverage", contains: scenario === "remove", editable: true }]
      const calls = fakeUi(records)
      const controller = controllerFor(tree)
      if (scenario === "reject") {
        controller.connect()
        await controller.onMenuOpen()
        await flush()
        window.mcpUI.callTool = async () => { throw new Error("Nope") }
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        await controller.toggle(eventStub(), item)
        if (tree.error.textContent !== "Nope") throw new Error(`rejection message: ${tree.error.textContent}`)
        console.log("ok")
        return
      }

      controller.connect()
      await controller.onMenuOpen()
      await flush()
      if (scenario === "viewonly") {
        const locked = [...tree.menu.querySelectorAll("[data-flat-pack-dropdown-item]")].find((item) => {
          return item.textContent.includes("View only")
        })
        if (!locked || locked.disabled !== true) throw new Error("view-only row should be disabled")
        if (!locked.classList.contains("opacity-50")) throw new Error("view-only row should use FlatPack disabled classes")
        if (locked.getAttribute("form")) throw new Error("view-only row should have no form")
        const before = calls.length
        const click = eventStub()
        click.target = locked
        controller.onMenuClick(click)
        await flush()
        if (calls.length !== before) throw new Error(`view-only click called ${aliases(calls.slice(before))}`)
        console.log("ok")
        return
      }
      if (scenario === "text") {
        window.mcpUI.callTool = async (alias, payload, options) => {
          calls.push({ alias, payload, options })
          return { records: [{ id: "list-2", name: "<b>x</b>", contains: false }] }
        }
        await controller.refreshLists()
        const label = tree.menu.querySelector("span")
        if (label.textContent !== "<b>x</b>") throw new Error("textContent name")
        if (label.children.length) throw new Error("name must not build HTML children")
        if (tree.menu.querySelector("b")) throw new Error("innerHTML would create a b")
        console.log("ok")
        return
      }

      if (scenario === "heart") {
        assertHeart(tree, false)
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        await controller.toggle(eventStub(), item)
        assertHeart(tree, true)
        const pressed = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        await controller.toggle(eventStub(), pressed)
        assertHeart(tree, false)
        console.log("ok")
        return
      }

      if (scenario === "add" || scenario === "remove") {
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        item.dataset.listId = "list-1"
        await controller.toggle(eventStub(), item)
        const expected = scenario === "remove"
          ? ["list_lists", "list_lists", "remove_from_list", "list_lists"]
          : ["list_lists", "list_lists", "add_to_list", "list_lists"]
        if (JSON.stringify(aliases(calls)) !== JSON.stringify(expected)) {
          throw new Error(aliases(calls).join(","))
        }
        if (calls[1].options.applyRecord !== false) throw new Error("applyRecord false")
        console.log("ok")
        return
      }

      if (scenario === "create" || scenario === "createaddfail") {
        tree.name.value = "Shelf"
        tree.panel.hidden = false
        controller.recordingIdValue = "$record.id"
        if (scenario === "createaddfail") {
          const original = window.mcpUI.callTool
          window.mcpUI.callTool = async (alias, payload, options) => {
            if (alias === "add_to_list") {
              calls.push({ alias, payload, options })
              throw new Error("Nope")
            }
            return original(alias, payload, options)
          }
        }
        await controller.create(eventStub())
        if (JSON.stringify(aliases(calls)) !== JSON.stringify(["list_lists", "list_lists", "create_list", "add_to_list", "list_lists"])) {
          throw new Error(aliases(calls).join(","))
        }
        const addCall = calls.find((call) => call.alias === "add_to_list")
        if (addCall.payload.id !== "list-new") throw new Error(`add id ${addCall.payload.id}`)
        if (addCall.payload.recording_id !== "rec-1") throw new Error(`add recording ${addCall.payload.recording_id}`)
        if (tree.name.value !== "") throw new Error("cleared name")
        if (!tree.menu.textContent.includes("Shelf")) throw new Error("created row")
        if (scenario === "createaddfail") {
          if (tree.error.textContent !== "Nope") throw new Error(`add failure message: ${tree.error.textContent}`)
          if (tree.panel.hidden !== false) throw new Error("keep panel open after add failure")
          console.log("ok")
          return
        }
        if (tree.panel.hidden !== true) throw new Error("closed panel")
        const created = [...tree.menu.querySelectorAll("[data-flat-pack-dropdown-item]")].find((item) => {
          return item.textContent.includes("Shelf")
        })
        if (created.querySelector("[data-recording-studio-lists--add-to-list-target='check']")?.hasAttribute("hidden")) {
          throw new Error("new list should be checked")
        }
        console.log("ok")
        return
      }

      if (scenario === "addmiss") {
        window.mcpUI.callTool = async (alias, payload, options) => {
          calls.push({ alias, payload, options })
          if (alias === "add_to_list") return { contains: true }
          return { records: [{ id: "list-1", name: "Launch coverage", contains: false, editable: true }] }
        }
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        item.dataset.listId = "list-1"
        await controller.toggle(eventStub(), item)
        const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
        if (!mark.hasAttribute("hidden")) throw new Error("add must not stay checked when list_lists contains is false")
        console.log("ok")
        return
      }

      if (scenario === "stale") {
        const two = [...tree.menu.querySelectorAll("[data-flat-pack-dropdown-item]")].find((item) => {
          return item.textContent.includes("Launch coverage")
        })
        const mark = two.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
        mark.removeAttribute("hidden")
        await controller.refreshLists()
        if (!mark.hasAttribute("hidden")) throw new Error("same list_lists payload must clear a stale check")
        console.log("ok")
        return
      }

      if (scenario === "optimistic") {
        let finishAdd
        window.mcpUI.callTool = async (alias, payload, options) => {
          calls.push({ alias, payload, options })
          if (alias === "add_to_list") {
            await new Promise((resolve) => { finishAdd = resolve })
            return { contains: true }
          }
          if (alias === "list_lists") {
            return { records: [{ id: "list-1", name: "Launch coverage", contains: true, editable: true }] }
          }
          throw new Error(`Unknown action: ${alias}`)
        }
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        item.dataset.listId = "list-1"
        const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
        const done = controller.toggle(eventStub(), item)
        await flush()
        if (mark.hasAttribute("hidden")) throw new Error("optimistic check should show before add returns")
        if (!item.disabled) throw new Error("row should be disabled while the call is in flight")
        finishAdd()
        await done
        if (mark.hasAttribute("hidden")) throw new Error("successful add should stay checked")
        console.log("ok")
        return
      }

      if (scenario === "rollback") {
        window.mcpUI.callTool = async (alias, payload, options) => {
          calls.push({ alias, payload, options })
          if (alias === "add_to_list") throw new Error("Nope")
          return { records: [{ id: "list-1", name: "Launch coverage", contains: false, editable: true }] }
        }
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        item.dataset.listId = "list-1"
        const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
        await controller.toggle(eventStub(), item)
        if (!mark.hasAttribute("hidden")) throw new Error("rejected add should roll the check back")
        if (tree.error.textContent !== "Nope") throw new Error(`rejection message: ${tree.error.textContent}`)
        console.log("ok")
        return
      }

      if (scenario === "errorresult") {
        window.mcpUI.callTool = async (alias, payload, options) => {
          calls.push({ alias, payload, options })
          if (alias === "add_to_list") return { isError: true, error: "List is full" }
          return { records: [{ id: "list-1", name: "Launch coverage", contains: false, editable: true }] }
        }
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        item.dataset.listId = "list-1"
        const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
        await controller.toggle(eventStub(), item)
        if (!mark.hasAttribute("hidden")) throw new Error("error result should roll the check back")
        if (tree.error.textContent !== "List is full") throw new Error(`error result message: ${tree.error.textContent}`)
        console.log("ok")
        return
      }

      if (scenario === "formerror") {
        let finishAdd
        window.mcpUI.callTool = async (alias, payload, options) => {
          calls.push({ alias, payload, options })
          if (alias === "add_to_list") {
            await new Promise((resolve) => { finishAdd = resolve })
            throw new Error("Nope")
          }
          return { records: [{ id: "list-1", name: "Launch coverage", contains: false, editable: true }] }
        }
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        item.dataset.listId = "list-1"
        const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
        const done = controller.toggle(eventStub(), item)
        await flush()
        document.dispatchEvent({ type: "mcp-ui:form-error", detail: { message: "Nope" } })
        finishAdd()
        await done
        if (!mark.hasAttribute("hidden")) throw new Error("form-error should roll the check back")
        if (tree.error.textContent !== "Nope") throw new Error(`form-error message: ${tree.error.textContent}`)
        console.log("ok")
        return
      }

      if (scenario === "strict") {
        window.mcpUI.callTool = async (alias, payload, options) => {
          calls.push({ alias, payload, options })
          return { records: [{ id: "list-1", name: "Launch coverage", contains: "true", editable: true }] }
        }
        await controller.refreshLists()
        const item = tree.menu.querySelector("[data-flat-pack-dropdown-item][form]")
        const mark = item.querySelector("[data-recording-studio-lists--add-to-list-target='check']")
        if (!mark.hasAttribute("hidden")) throw new Error("string contains must not check")
        window.mcpUI.callTool = async () => {
          return { result: { records: [{ id: "list-1", name: "Launch coverage", contains: true, editable: true }] } }
        }
        await controller.refreshLists()
        if (mark.hasAttribute("hidden")) throw new Error("nested records with contains true must check")
        console.log("ok")
        return
      }

      throw new Error(scenario)
    }
  JS

  private_constant :HARNESS
end
