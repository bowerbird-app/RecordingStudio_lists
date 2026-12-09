if (document.querySelector("[data-recording-studio-lists--add-to-list-mcp-value='true']")) {
  const empty = new URLSearchParams(window.location.search).has("empty")
  let records = empty
    ? []
    : [
        { id: "list-saved", name: "Launch coverage", contains: true, editable: true },
        { id: "list-quiet", name: "Quiet shelf", contains: false, editable: true },
        { id: "list-locked", name: "View only", contains: true, editable: false }
      ]

  window.mcpUI = {
    data() {
      return { id: "preview-record" }
    },
    async callTool(alias, payload = {}) {
      if (alias === "list_lists") return { records: records.map((row) => ({ ...row })) }
      if (alias === "add_to_list") {
        records = records.map((row) => (row.id === payload.id ? { ...row, contains: true } : row))
        return { contains: true }
      }
      if (alias === "remove_from_list") {
        records = records.map((row) => (row.id === payload.id ? { ...row, contains: false } : row))
        return { contains: false }
      }
      if (alias === "create_list") {
        const row = { id: `list-${records.length + 1}`, name: payload.name, contains: false, editable: true }
        records = [...records, row]
        return row
      }
      throw new Error(`Unknown action: ${alias}`)
    }
  }

  document.documentElement.setAttribute("data-mcp-ui-ready", "")
  document.dispatchEvent(new Event("mcp-ui:ready"))
}
