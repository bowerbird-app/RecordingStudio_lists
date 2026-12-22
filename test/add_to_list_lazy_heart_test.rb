# frozen_string_literal: true

require "open3"

require_relative "test_helper"

class AddToListLazyHeartTest < Minitest::Test
  CONTROLLER = File.expand_path(
    "../app/javascript/recording_studio_lists/controllers/add_to_list_controller.js",
    __dir__
  )

  def test_modal_click_sets_frame_src_once
    source = File.read(CONTROLLER)
    source = source.sub(/\Aimport .+\n+/, "")
    source = source.sub(
      "export default class extends Controller",
      "class Controller {}\nclass AddToListController extends Controller"
    )

    output, status = Open3.capture2e("node", "--input-type=module", "--eval", "#{source}\n#{MODAL_HARNESS}")

    assert status.success?, output
    assert_equal "ok", output.strip
  end

  def test_lazy_menu_rebinds_after_frame_load_and_hides_the_check_on_remove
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
      "data-flat-pack--button-dropdown-target": "trigger"
    })
    const heart = el("svg")
    trigger.append(heart)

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

    root.setAttribute("data-controller", "recording-studio-lists--add-to-list")
    root.setAttribute("data-recording-studio-lists--add-to-list-recording-id-value", "rec")

    const nodes = { "add-to-list-menu-1": menu, "add-to-list-1-list": form }
    globalThis.document = {
      getElementById(id) { return nodes[id] || null },
      querySelector() { return null },
      querySelectorAll() { return [] },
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
    if (trigger.hasAttribute("aria-pressed")) throw new Error("web heart should stay unpressed")
    console.log("ok")
  JS

  MODAL_HARNESS = <<~JS
    class Frame {
      constructor() { this.attrs = {} }
      getAttribute(name) { return this.attrs[name] }
      setAttribute(name, value) { this.attrs[name] = value }
    }

    const frame = new Frame()
    const controller = new AddToListController()
    controller.frameIdValue = "add-to-list-modal-frame-1"
    controller.modalSrcValue = "/lists/add_to_list_modal?recording_id=rec&sequence=1"
    controller.menuFrame = () => frame
    controller.loadModalFrame()
    if (frame.getAttribute("src") !== controller.modalSrcValue) throw new Error("click must set the frame src")
    controller.loadModalFrame()
    if (frame.getAttribute("src") !== controller.modalSrcValue) throw new Error("a second click must keep the same src")
    console.log("ok")
  JS
end
