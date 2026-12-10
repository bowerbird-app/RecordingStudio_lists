if (document.querySelector("[data-recording-studio-lists--add-to-list-mcp-value='true']")) {
  const empty = new URLSearchParams(window.location.search).has("empty")
  const RECORD_OUT = "preview-out"
  const RECORD_IN = "preview-in"
  const RECORD_EMPTY = "preview-empty"
  const sectionRecords = {
    "add-to-list-out": RECORD_OUT,
    "add-to-list-in": RECORD_IN,
    "add-to-list-menu": RECORD_IN,
    "add-to-list-empty": RECORD_EMPTY
  }

  const lists = (onList) => [
    { id: "list-saved", name: "Launch coverage", contains: onList, editable: true },
    { id: "list-quiet", name: "Quiet shelf", contains: false, editable: true },
    { id: "list-locked", name: "View only", contains: onList, editable: false }
  ]

  const stores = {
    [RECORD_OUT]: empty ? [] : lists(false),
    [RECORD_IN]: empty ? [] : lists(true),
    [RECORD_EMPTY]: []
  }

  document.querySelectorAll("[data-recording-studio-lists--add-to-list-mcp-value='true']").forEach((root) => {
    const recordingId = sectionRecords[root.closest("section")?.id]
    if (recordingId) {
      root.setAttribute("data-recording-studio-lists--add-to-list-recording-id-value", recordingId)
    }
  })

  window.mcpUI = {
    data() {
      return { id: RECORD_IN }
    },
    async callTool(alias, payload = {}) {
      const recordingId = payload.recording_id || RECORD_IN
      const rows = () => (stores[recordingId] || stores[RECORD_IN]).map((row) => ({ ...row }))
      if (alias === "list_lists") return { records: rows() }
      if (alias === "add_to_list") {
        stores[recordingId] = (stores[recordingId] || []).map((row) => (
          row.id === payload.id ? { ...row, contains: true } : row
        ))
        return { contains: true }
      }
      if (alias === "remove_from_list") {
        stores[recordingId] = (stores[recordingId] || []).map((row) => (
          row.id === payload.id ? { ...row, contains: false } : row
        ))
        return { contains: false }
      }
      if (alias === "create_list") {
        const row = {
          id: `list-${(stores[recordingId] || []).length + 1}`,
          name: payload.name,
          contains: false,
          editable: true
        }
        stores[recordingId] = [...(stores[recordingId] || []), row]
        return { id: row.id, name: row.name }
      }
      throw new Error(`Unknown action: ${alias}`)
    }
  }

  document.documentElement.setAttribute("data-mcp-ui-ready", "")
  document.dispatchEvent(new Event("mcp-ui:ready"))
}
