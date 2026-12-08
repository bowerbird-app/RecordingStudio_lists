# frozen_string_literal: true

require "open3"

require_relative "test_helper"

class AddToListMcpMenuMoveTest < Minitest::Test
  def test_open_menu_move_to_body_then_refresh_rows
    output, status = Open3.capture2e("node", "--eval", HARNESS)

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

      getAttribute(name) {
        return Object.prototype.hasOwnProperty.call(this.attrs, name) ? this.attrs[name] : null
      }

      setAttribute(name, value) {
        this.attrs[name] = String(value)
      }

      appendChild(child) {
        if (child.parentNode) child.parentNode.removeChild(child)
        child.parentNode = this
        this.children.push(child)
        return child
      }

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

      cloneNode(deep) {
        const copy = new Node(this.tagName, this.nodeType)
        copy.attrs = { ...this.attrs }
        copy._text = this._text
        if (deep) {
          this.children.forEach((child) => copy.appendChild(child.cloneNode(true)))
        }
        return copy
      }

      matches(selector) {
        return matchSelector(this, selector)
      }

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
      const match = selector.match(/^([a-z]+)?(?:\[([^=\]]+)(?:=['"]([^'"]*)['"])?\])?$/i)
      if (!match) throw new Error(`selector ${selector}`)
      const tag = match[1]
      const attr = match[2]
      const expected = match[3]
      if (tag && node.tagName !== tag.toUpperCase()) return false
      if (!attr) return true
      const value = node.getAttribute(attr)
      if (value == null) return false
      if (expected === undefined) return true
      return value === expected
    }

    function el(tag, attrs = {}, children = []) {
      const node = new Node(tag)
      Object.entries(attrs).forEach(([name, value]) => node.setAttribute(name, value))
      children.forEach((child) => node.appendChild(typeof child === "string" ? text(child) : child))
      return node
    }

    function text(value) {
      const node = new Node(null, 3)
      node._text = value
      return node
    }

    const document = {
      body: el("body")
    }

    const templateButton = el("button", {
      "data-mcp-call": "add_to_list",
      "data-mcp-refresh": "lists-1"
    }, [
      el("span", { "data-mcp-text": "name" }, ["Name"]),
      el("svg", { "data-mcp-pressed-show": "on" })
    ])
    const template = el("template", { "data-mcp-list-field": "records" }, [templateButton])
    template.content = el("fragment", {}, [templateButton.cloneNode(true)])
    template.content.nodeType = 11

    const form = el("form", {
      "data-mcp-form": "create_list",
      "data-mcp-refresh": "lists-1"
    })
    const menu = el("div", {
      "class": "fp-button-dropdown__menu",
      "data-mcp-load": "list_lists",
      "data-mcp-args": '{"recording_id":"$record.id"}',
      "data-mcp-region": "lists-1"
    }, [template, form])
    const wrapper = el("div", { "data-controller": "flat-pack--button-dropdown" }, [
      el("button", { "data-mcp-pressed-any": "lists-1" }),
      menu
    ])
    const root = el("div", { id: "picker" }, [wrapper])
    document.body.appendChild(root)

    function ensureMenuInBody() {
      if (menu.parentElement === document.body) return
      document.body.appendChild(menu)
    }

    ensureMenuInBody()
    if (menu.parentElement !== document.body) throw new Error("menu should move to body")
    if (root.querySelector("[data-mcp-load]")) throw new Error("load left the wrapper")
    if (menu.querySelector("[data-mcp-list-field]") !== template) throw new Error("template left the load node")
    if (menu.querySelector("[data-mcp-form]") !== form) throw new Error("form left the load node")
    if (wrapper.querySelector("[data-mcp-pressed-any]").getAttribute("data-mcp-pressed-any") !== "lists-1") {
      throw new Error("heart still names the live region")
    }

    function bindList(host, records) {
      const listTemplate = host.querySelector("[data-mcp-list-field]")
      const source = listTemplate.content || listTemplate
      let node = listTemplate.parentNode.children[listTemplate.parentNode.children.indexOf(listTemplate) + 1]
      while (node && node.getAttribute && node.getAttribute("data-mcp-list-item") != null) {
        const next = listTemplate.parentNode.children[listTemplate.parentNode.children.indexOf(node) + 1]
        listTemplate.parentNode.removeChild(node)
        node = next
      }
      let last = listTemplate
      records.forEach((record) => {
        const clone = source.children[0].cloneNode(true)
        clone.setAttribute("data-mcp-list-item", "")
        clone.setAttribute("data-mcp-pressed", record.contains ? "true" : "false")
        clone.querySelector("[data-mcp-text]").textContent = record.name
        const parent = listTemplate.parentNode
        const index = parent.children.indexOf(last)
        const ref = parent.children[index + 1] || null
        parent.insertBefore(clone, ref)
        last = clone
      })
    }

    bindList(menu, [{ name: "Launch coverage", contains: true }])
    if (!menu.textContent.includes("Launch coverage")) throw new Error("refresh should paint the row")
    if (menu.querySelector("[data-mcp-list-item]").getAttribute("data-mcp-pressed") !== "true") {
      throw new Error("checked row stays pressed")
    }
    if (menu.querySelector("[data-mcp-pressed-show]").getAttribute("data-mcp-pressed-show") !== "on") {
      throw new Error("check keeps pressed-show")
    }
    if (menu.querySelector("[data-mcp-form]").getAttribute("data-mcp-refresh") !== "lists-1") {
      throw new Error("create still points at the region")
    }

    bindList(menu, [
      { name: "Launch coverage", contains: true },
      { name: "Quiet shelf", contains: false }
    ])
    const rows = menu.querySelectorAll("[data-mcp-list-item]")
    if (rows.length !== 2) throw new Error("refresh replaces painted rows")
    if (!menu.textContent.includes("Quiet shelf")) throw new Error("second refresh adds the new list")
    console.log("ok")
  JS
end
