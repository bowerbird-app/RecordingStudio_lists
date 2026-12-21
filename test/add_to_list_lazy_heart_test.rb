# frozen_string_literal: true

require "open3"

require_relative "test_helper"

class AddToListLazyHeartTest < Minitest::Test
  CONTROLLER = File.expand_path(
    "../app/javascript/recording_studio_lists/controllers/add_to_list_controller.js",
    __dir__
  )

  def test_lazy_menu_rebinds_after_frame_load_and_clears_the_heart_on_remove
    source = File.read(CONTROLLER)
    source = source.sub(/\Aimport .+\n+/, "")
    source = source.sub(
      "export default class extends Controller",
      "class Controller {}\nclass AddToListController extends Controller"
    )

    output, status = Open3.capture2e("node", "--input-type=module", "--eval", "#{source}\n#{HARNESS}")

    assert status.success?, output
    assert_equal "ok", output.strip
  end

  HARNESS = <<~'JS'
    class Node {
      constructor(tag) {
        this.tagName = String(tag).toUpperCase()
        this.attrs = {}
        this.children = []
        this.parentNode = null
        this.dataset = {}
        this.listeners = {}
        this._hidden = false
      }

      get hidden() { return this._hidden }
      set hidden(value) {
        this._hidden = Boolean(value)
        if (this._hidden) this.attrs.hidden = ""
        else delete this.attrs.hidden
      }

      get value() { return this.attrs.value || "" }

      remove() {
        if (!this.parentNode) return
        this.parentNode.children = this.parentNode.children.filter((child) => child !== this)
        this.parentNode = null
      }

      setAttribute(name, value) {
        this.attrs[name] = String(value)
        if (name === "hidden") this._hidden = true
      }

      removeAttribute(name) {
        delete this.attrs[name]
        if (name === "hidden") this._hidden = false
      }

      hasAttribute(name) {
        return Object.prototype.hasOwnProperty.call(this.attrs, name)
      }

      getAttribute(name) {
        return this.hasAttribute(name) ? this.attrs[name] : null
      }

      append(child) {
        child.parentNode = this
        this.children.push(child)
      }

      addEventListener(name, handler) {
        this.listeners[name] ||= []
        this.listeners[name].push(handler)
      }

      removeEventListener(name, handler) {
        this.listeners[name] = (this.listeners[name] || []).filter((item) => item !== handler)
      }

      querySelector(selector) {
        return this.querySelectorAll(selector)[0] || null
      }

      querySelectorAll(selector) {
        const found = []
        const visit = (node) => {
          node.children.forEach((child) => {
            if (matches(child, selector)) found.push(child)
            visit(child)
          })
        }
        visit(this)
        return found
      }

      closest(selector) {
        let node = this
        while (node) {
          if (matches(node, selector)) return node
          node = node.parentNode
        }
        return null
      }

      contains(node) {
        if (node === this) return true
        return this.children.some((child) => child.contains(node))
      }
    }

    function matches(node, selector) {
      if (selector === "button") return node.tagName === "BUTTON"
      if (selector === "[data-flat-pack-dropdown-item]") {
        return node.attrs["data-flat-pack-dropdown-item"] === "true"
      }
      if (selector === "[data-flat-pack-dropdown-item][form]") {
        return node.attrs["data-flat-pack-dropdown-item"] === "true" && node.hasAttribute("form")
      }
      const attr = selector.match(/^\[([^=\]]+)(?:=['"]?([^'"\]]+)['"]?)?\]$/)
      if (!attr) return false
      if (!node.hasAttribute(attr[1])) return false
      return attr[2] == null || node.attrs[attr[1]] === attr[2]
    }

    function el(tag, attrs = {}) {
      const node = new Node(tag)
      Object.entries(attrs).forEach(([name, value]) => node.setAttribute(name, value))
      return node
    }

    const menu = el("div", { id: "add-to-list-menu-1" })
    const trigger = el("button", {
      "data-flat-pack--button-dropdown-target": "trigger",
      "aria-pressed": "true"
    })
    const outline = el("svg", { "data-recording-studio-lists-trigger": "outline", hidden: "" })
    const solid = el("svg", { "data-recording-studio-lists-trigger": "solid" })
    trigger.append(outline)
    trigger.append(solid)

    const root = new Node("div")
    root.menuIdValue = "add-to-list-menu-1"
    root.frameIdValue = "add-to-list-menu-frame-1"
    root.append(trigger)
    root.querySelector = Node.prototype.querySelector
    root.querySelectorAll = Node.prototype.querySelectorAll

    const form = el("form", {
      id: "add-to-list-1-list",
      action: "/lists/list/items/rec"
    })
    form.dataset.addUrl = "/lists/list/items"
    form.dataset.removeUrl = "/lists/list/items/rec"
    form.append(el("input", { name: "_method", value: "delete" }))
    form.append(el("input", { name: "recording_id", value: "rec" }))

    const check = el("svg", { "data-recording-studio-lists--add-to-list-target": "check" })
    const row = el("button", {
      "data-flat-pack-dropdown-item": "true",
      form: "add-to-list-1-list"
    })
    row.append(check)
    const reveal = el("button", {
      "data-flat-pack-dropdown-item": "true",
      "data-recording-studio-lists--add-to-list-target": "reveal"
    })

    const sibling = new Node("div")
    sibling.setAttribute("data-controller", "recording-studio-lists--add-to-list")
    sibling.setAttribute("data-recording-studio-lists--add-to-list-recording-id-value", "rec")
    const siblingTrigger = el("button", { "aria-pressed": "true" })
    const siblingOutline = el("svg", { "data-recording-studio-lists-trigger": "outline", hidden: "" })
    const siblingSolid = el("svg", { "data-recording-studio-lists-trigger": "solid" })
    siblingTrigger.append(siblingOutline)
    siblingTrigger.append(siblingSolid)
    sibling.append(siblingTrigger)
    sibling.querySelector = Node.prototype.querySelector

    root.setAttribute("data-controller", "recording-studio-lists--add-to-list")
    root.setAttribute("data-recording-studio-lists--add-to-list-recording-id-value", "rec")

    const nodes = { "add-to-list-menu-1": menu, "add-to-list-1-list": form }
    globalThis.document = {
      getElementById(id) { return nodes[id] || null },
      querySelector() { return null },
      querySelectorAll(selector) {
        if (selector === "[data-controller~='recording-studio-lists--add-to-list']") return [root, sibling]
        return []
      },
      addEventListener() {},
      removeEventListener() {}
    }
    globalThis.fetch = async () => ({ ok: true })
    globalThis.FormData = class {
      constructor(form) { this.form = form }
    }

    const controller = new AddToListController()
    controller.element = root
    controller.menuIdValue = "add-to-list-menu-1"
    controller.frameIdValue = "add-to-list-menu-frame-1"
    controller.mcpValue = false
    controller.recordingIdValue = "rec"
    controller.connect()

    menu.append(form)
    menu.append(row)
    menu.append(reveal)
    controller.onFrameLoad({ target: { id: "add-to-list-menu-frame-1" } })

    if (controller.revealButton !== reveal) throw new Error("lazy frame load must rebind the List action")

    await controller.toggle({ preventDefault() {}, stopPropagation() {} }, row)

    if (!check.hasAttribute("hidden")) throw new Error("remove should hide the check")
    if (trigger.getAttribute("aria-pressed") !== "false") {
      throw new Error(`heart stayed pressed: ${trigger.getAttribute("aria-pressed")}`)
    }
    if (outline.hasAttribute("hidden")) throw new Error("outline heart should show after remove")
    if (!solid.hasAttribute("hidden")) throw new Error("solid heart should hide after remove")
    if (siblingTrigger.getAttribute("aria-pressed") !== "false") {
      throw new Error("sibling heart stayed pressed after remove")
    }
    if (siblingOutline.hasAttribute("hidden")) throw new Error("sibling outline heart should show after remove")
    console.log("ok")
  JS
end
