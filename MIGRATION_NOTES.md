# Migration Notes

## Upgrading To 0.26.0

No database migration is needed.

### What Changed

- Development and dummy Gemfiles pin the current Recording Studio GitHub tags: Recording Studio `v7.17.0`, Flatpack `v0.5.42`, Orderable `v0.13.0`, Accessible `v0.71.0`, Trashable `v1.4.0`, Metrics `v0.12.0`, MCP UI `v0.16.0`, Admin `v2.34.1`, API `v1.33.0`, Icons `v0.6.0`, Logs `v0.10.0`, and Moveable `v6.2.0`. The dummy also pins Root Switchable `v0.23.0` and Cache `v0.11.0`.
- Gemspec runtime floors are unchanged.
- Hosts on API `>= 1.26` still need `config.root_type` (the dummy uses `"Workspace"`).
- Hosts that render `recording_studio/default_layout` without calling `recording_studio_layout` need `helper RecordingStudio::LayoutHelper`. The dummy ApplicationController now includes that helper.

### Upgrade Steps

Pin `v0.26.0`. No migration is required. Hosts that copy the dummy or development pins should move those GitHub tags with this release.

## Upgrading To 0.25.1

No database migration is needed.

### What Changed

- List items may point at a recording in another workspace when `target_readable` allows it. The default is Accessible `:view` on that recording. Omit `actor:` and add and items use `Current.actor` when it is defined. With no actor, add rejects a different workspace and items return only same-workspace members.
- Hosts set `RecordingStudioLists.configuration.target_readable` for published-visibility. Lists does not call Presskits, Publishable, or Users.
- Add, remove, and create still need `:edit` on the list and on the current workspace. Lists are still created under `current_root_recording`.
- `RecordingStudio::Lists.items(list, actor:)` omits items that actor cannot read. The list page passes `current_actor`.
- `recording_studio_add_to_list(..., presentation: :modal, sign_in_url:)` paints a cache-safe heart. The first HTML has no auth check and no frame `src`. Click loads `GET /lists/add_to_list_modal`.
- `sign_in_url` and `return_to` drop `javascript:` and other unsafe schemes. `return_to` stays a same-origin path. `sign_in_url` may be a path or a same-host `http`/`https` URL. Signed-out modal loads do not look up `recording_id`. Signed-in `GET /lists/add_to_list_modal`, `POST /lists`, `POST /lists/:id/items`, `list_add`, and list index `recording_id` treat an unreadable `recording_id` the same as a missing one.
- If the host authenticates every engine request, skip that check for `GET /lists/add_to_list_modal` so a signed-out visitor still receives the prompt.

### Upgrade Steps

Pin `v0.25.1`. No migration is required. Dropdown callers stay the same. For a cached or embedded heart, pass `presentation: :modal` and a sign-in URL. If guests should save published records, set `config.target_readable`.

## Upgrading To 0.25.0

No database migration is needed.

### What Changed

- Index rows are list names. List is a registered page action. On the full page it opens `/lists/new`. Inside a modal it pushes the new-list form in that modal.
- Edit and Delete are registered page actions on the list page. Delete sits under More. A view-only actor can open the list and does not see those controls. Delete in a modal stays in that modal and returns to the lists index.
- Item remove on the list page is a trash button. The first click shows Confirm and Cancel. Confirm removes the item. Hosts that replaced the list show view keep that override.
- The gem requires Flatpack `>= 0.3.14`. Development and dummy apps pin tag `v0.5.26`.

### Upgrade Steps

No migration is required. Hosts need Flatpack `>= 0.3.14`. Hosts that replaced the list views keep those overrides. The list show view uses a trash button for item remove. On the full page, List opens `/lists/new`. The `new-list` dialog, `/lists/new`, and `X-Lists-Menu: 1` stay available.

## Upgrading To 0.24.1


No database migration is needed.

### What Changed

- Accessible lists and membership lookups are memoized for the request. A write through `RecordingStudio::Lists` clears that request state.
- `recording_studio_preload_add_to_list(recordings)` loads membership for several recordings in one query.
- The web add-to-list menu loads in a lazy Turbo Frame from `GET /lists/add_to_list_menu`. The first paint is the same trigger as before.
- MCP add-to-list still paints rows on the card.

### Upgrade Steps

Pin `v0.24.1`. No migration is required. Web callers of `recording_studio_add_to_list` stay the same. Hosts that copied `_add_to_list.html.erb` should keep the trigger on the page and load list rows through the frame. Hosts that render a grid of hearts can call `recording_studio_preload_add_to_list(recordings)` before the loop.

## Upgrading To 0.24.0

No database migration is needed.

### What Changed

- The lists index, new list form, list page, and edit form render inside a Flatpack navigable modal when the request `Turbo-Frame` header is `<modal id>-screen`.
- Full-page screens stay the same. List on the full-page index still opens the `new-list` dialog. A save there still closes it, shows "List created.", and puts the name on the index.
- Inside any other modal, List opens the new-list form in that modal. A save stays in the modal and opens the new list.
- On the list page inside a modal, the description and item count render in the screen body. Flatpack 0.2.27 has no subtitle slot on a modal screen. A member name leaves the modal and opens that record on the full page.
- Inside a modal, Edit list and Delete list sit on the row. The full page still uses the Actions menu.
- `X-Lists-Menu: 1` still returns JSON.

### Upgrade Steps

Pin `v0.24.0`. No migration is required. The Flatpack floor stays `>= 0.2.27`. Pick a modal id other than `new-list`. That id is the dialog on the full-page index. Hosts that replaced the list views keep those overrides. See the README section "Open a list screen in a modal".

## Upgrading To 0.23.0

No database migration is needed.

### What Changed

- List on the lists index opens the new-list form in a dialog. `/lists/new` is still the full-page form.
- Saving from the dialog closes it, shows "List created.", and the new name is on the index. A blank name stays in the dialog.
- Create list starts in the default button style and turns primary after a field changes, on the dialog and on `/lists/new`.
- Full-page create still redirects. `X-Lists-Menu: 1` still returns JSON.
- The gem requires Flatpack `>= 0.2.27`. Development and dummy apps pin tag `v0.2.27`.

### Upgrade Steps

Pin `v0.23.0` and Flatpack `>= 0.2.27`. No migration is required. Hosts that replaced the lists index or new-list views keep those overrides. Web add-to-list and the menu create API stay the same.

## Upgrading To 0.22.0

No database migration is needed.

### What Changed

- Development and dummy Gemfiles pin `recording_studio_api` `v1.31.0` (`~> 1.31`). The gemspec does not depend on it.
- `name` and `description` types are declared on `output_keys`. `description` is nullable. `contains` and `editable` declare `type: "boolean"` on the field.
- `details_schema` stays the create and update input. A field `openapi` hash is no longer an output type.

### Upgrade Steps

Pin `v0.22.0`. No migration is required. Hosts that load Recording Studio API with this gem need `recording_studio_api` `>= 1.31.0` and `< 2`. Response bodies stay the same.

## Upgrading To 0.21.2

No database migration is needed.

### What Changed

- The add-to-list name field stretches to the menu. A long list name no longer leaves Name at the input's intrinsic width.
- Save stays a compact button at the start of that stack.

### Upgrade Steps

Pin `v0.21.2`. No migration is required. Web callers stay the same. No widget rebuild. Hosts that copied `_add_to_list.html.erb` should lay the create form out with `FlatPack::Stack` (`gap: :sm`, `align: :stretch`) and keep Save in a nested stack with `align: :start`.

## Upgrading To 0.21.1

No database migration is needed.

### What Changed

- Card add-to-list uses `window.mcpUI.data().list_recording_id` when that is a non-empty string, then `window.mcpUI.data().id`, then the Stimulus recording id when it is not `$record.id`.
- Host gems may send optional `list_recording_id` on the widget payload when the card's `id` is not the recording a list should hold.

### Upgrade Steps

Pin `v0.21.1`. No migration is required. Web callers stay the same. Hosts must regenerate the widget bundle (`bin/rails recording_studio_mcp_ui:widgets:entrypoint`, then esbuild).

## Upgrading To 0.21.0

No database migration is needed.

### What Changed

- Removing a record that is not on the list is rejected (`RecordingStudio::Lists::NotOnList`, "That isn't on this list.").
- A successful remove still returns `contains: false`.

### Upgrade Steps

Pin `v0.21.0`. No migration is required. Web callers stay the same. Callers must handle `RecordingStudio::Lists::NotOnList`. A missing member is no longer success.

## Upgrading To 0.20.4

No database migration is needed.

### What Changed

- Card add-to-list checks a row immediately, then confirms with `add_to_list` or `remove_from_list`. Failures roll the check back.
- Card add-to-list loads `list_lists` on connect so the first open can already show lists, and still refreshes on open. `window.mcpUI.data().lists` paints when present.
- With no preload, the first fetch shows "Looking for lists…" instead of "No lists yet."
- Lists registers `recording-studio-lists--add-to-list` with mcp_ui `>= 0.15.2` when that gem is loaded.

### Upgrade Steps

Pin `v0.20.4` and mcp_ui `>= 0.15.2`. No migration is required. Web callers stay the same. Hosts regenerate the widget bundle (`bin/rails recording_studio_mcp_ui:widgets:entrypoint`, then esbuild).

## Upgrading To 0.20.3

No database migration is needed.

### What Changed

- Card add-to-list paints the check from `contains === true` on each `list_lists` row. It keeps applying that boolean on every refresh, including when the list of lists did not change.
- `list_lists` membership ignores trashed list items, the same records the web list omits.

### Upgrade Steps

Pin `v0.20.3`. No migration is required. Web callers stay the same.

## Upgrading To 0.20.2

No database migration is needed.

### What Changed

- Card add-to-list updates existing menu rows in place when `list_lists` refreshes. It no longer removes and re-inserts every item while the FlatPack menu is open.
- Checked and view-only state still come from `contains` and `editable`.
- Focus stays on the row that had it. The open menu stays open.

### Upgrade Steps

Pin `v0.20.2`. No migration is required. Web callers stay the same.

## Upgrading To 0.20.1

No database migration is needed.

### What Changed

- Each add-to-list menu panel has a unique id (`add-to-list-menu-N`). The controller stores that id on the component root and finds the panel with `document.getElementById` after FlatPack moves it to `document.body`. It does not use a Stimulus `menu` target or a class-wide `querySelector`.
- Card mode calls `list_lists` when the dropdown opens, not when the controller connects.
- The component root sets `data-recording-studio-lists--add-to-list-recording-id-value` from `$record.id` in MCP mode and from the recording id on the web. Card calls replace that kit placeholder with `window.mcpUI.data().id`.
- `data-mcp-skip` is on the component root and the menu panel. It is not on the FlatPack trigger. MCP UI boot ignores bind and document click delegation inside skip. It does not call `preventDefault`.
- MCP "New list" is a button. Web still links to the new-list screen.
- MCP create calls `create_list`, then `add_to_list` with the new list's id and the current recording id (`window.mcpUI.data().id` when the Stimulus value is `$record.id`). A failed add still leaves the list. Web menu create already added the recording.

### Upgrade Steps

Pin `v0.20.1`. No migration is required. Web callers stay the same.

## Upgrading To 0.20.0

No database migration is needed.

### What Changed

- `recording_studio_add_to_list(mode: :mcp)` renders the same menu as web.
- Card mode is `data-recording-studio-lists--add-to-list-mcp-value` on that tree. The client does not sniff for mcp_ui to choose a path.
- The controller talks to mcp_ui 0.14.0: wait for `window.mcpUI` or `mcp-ui:ready`, read `window.mcpUI.data().id`, and `await window.mcpUI.callTool(alias, payload, { applyRecord: false })`.
- `data-mcp-skip` is on the component root and on the dropdown menu panel (`menu_attributes`). There are no other `data-mcp-*` attributes in this component.
- `RecordingStudioLists::AddToListMcp` and its attribute constants are removed.
- Web mode still posts to the lists routes. The card path does not fetch or post forms.
- `list_lists` with `recording_id` includes `editable` on each list. True means AccessibleLists `:edit` includes that list. False means view only. The card paints those rows with the FlatPack disabled dropdown item (`opacity-50 cursor-not-allowed`) and does not call add or remove.
- The card trigger heart is solid when any returned list has `contains: true`. Add, remove, and create refresh that from `list_lists`.

### Upgrade Steps

1. Pin lists `v0.20.0`.
2. Pin mcp_ui `v0.14.0`.
3. Register `recording-studio-lists--add-to-list` in the host widget bundle.
4. Remove any references to `RecordingStudioLists::AddToListMcp` or the old `data-mcp-load` / `data-mcp-call` picker markup.

## Upgrading To 0.19.1

No database migration is needed.

### What Changed

- `list_lists` with `recording_id` returns `contains` as true or false on every list in the response. It is no longer null when the caller can view the list but cannot change it.
- Add and remove still require `:edit`. A view-only row still has no add or remove call.
- MCP create-list sets `data-mcp-reset-on-success` on the create form. mcp_ui has not shipped that attribute yet. Web mode is unchanged.

### Upgrade Steps

Pin `v0.19.1`. No migration is required. Clients that read `contains` null as view-only should treat membership as a boolean.

## Upgrading To 0.19.0

No database migration is needed.

### What Changed

- `list_add` / `add_to_list` returns `contains: true` next to the existing list fields.
- `list_remove` / `remove_from_list` returns `contains: false` next to the existing list fields.
- `list_lists` with `recording_id` still returns `contains` as true, false, or null. Null means the caller can view the list but cannot change it (`AccessibleLists` with `:edit`).
- MCP add-to-list still sends `recording_id` from `$record.id` on the menu `data-mcp-load` / `data-mcp-args`.
- MCP create uses a closed `<details>` "+ List" row. The Name field and Save sit inside that details element. Web mode is unchanged.

### Upgrade Steps

Pin `v0.19.0`. No migration is required. Callers that omit `contains` on add and remove stay the same.

## Upgrading To 0.18.2

No database migration is needed.

### What Changed

- MCP `recording_studio_add_to_list` puts `data-mcp-load`, `data-mcp-args`, and `data-mcp-region` on the menu panel, next to the records template and create form.
- FlatPack still moves that panel to `document.body` when the menu opens. The load node, region, and template stay together, so a `list_lists` refresh can redraw the open menu.
- `data-mcp-refresh` and the heart's `data-mcp-pressed-any` still name that region.
- MCP row checks use `data-mcp-pressed-show="on"` and do not set `hidden`. The check shows when the row is pressed.
- Web mode is unchanged.

### Upgrade Steps

Pin `v0.18.2`. No migration is required. Web callers stay the same.

## Upgrading To 0.18.1

No database migration is needed.

### What Changed

- `create_list` treats `parent_id` as optional, the same way `list_lists` already does.
- A blank `parent_id` uses the connected workspace (`context.root_recording`) and still looks that id up in `context.scoped_recordings`.
- Passing `parent_id` still looks up that parent in scope and returns not found when it is outside scope.
- Index and create share `ListResource.connected_parent_recording`.
- MCP mode no longer sends a hidden `$record.root_id` `parent_id` on the create form. Web mode is unchanged.

### Upgrade Steps

Pin `v0.18.1`. Callers of `create_list` can omit `parent_id`. No migration is required.

## Upgrading To 0.18.0

No database migration is needed.

### What Changed

- MCP mode for `recording_studio_add_to_list` follows mcp_ui 0.13.0.
- An editable row calls `add_to_list`. The same row calls `remove_from_list` when it is already pressed. Both calls send `id` from `$item.id` and `recording_id` from `$record.id`.
- `create_list` sends `parent_id` from `$record.root_id`. The form sets `data-mcp-result="local"`, so the open record stays in place.
- Add, remove, and create refresh the list that `list_lists` loaded.
- The heart sets `data-mcp-pressed-any` on that list region. It is pressed when any row is pressed. The outline icon and the solid icon use `data-mcp-pressed-show`. `icon_variant:` does not replace that pair. Web mode still uses `icon_variant:`.
- A view-only row (`contains` null) still has no add or remove call.
- Web mode is unchanged. This release adds no access checks and no position column.
- Development and dummy Gemfiles pin `recording_studio_mcp_ui` `v0.13.0`. The gemspec does not depend on it. The apps do not load the engine.

### Upgrade Steps

Pin `v0.18.0` and mcp_ui `0.13.0` for MCP mode. No migration is required. Web callers stay the same. Register `remove_from_list` on the host widget.

## Upgrading To 0.17.0

No database migration is needed.

### What Changed

- `recording_studio_add_to_list` accepts `mode:`. The default is `:web`.
- Web mode still requires a recording and renders the same menu.
- `mode: :mcp` renders with no recording. A recording passed in that mode is ignored.
- On open the menu calls `list_lists` with `recording_id` set to `$record.id`.
- A row calls `add_to_list` with `$item.id` and `$record.id`. `data-mcp-result="local"` leaves the open record in place.
- `data-mcp-pressed-path="contains"` sets pressed only from a real boolean. A preview row also sets `data-mcp-pressed` and `aria-pressed`.
- The name field calls `create_list` with the typed name. Form submit in mcp_ui 0.12.0 does not resolve `$record` arguments and does not read `data-mcp-result`, so `parent_id` is not sent and the result can replace the open record. The menu does not reload after create.
- A control has one `data-mcp-call`. `remove_from_list` is not bound.
- The heart is not pressed from membership. The filled heart ships in mcp_ui 0.13.0. This release does not swap outline and solid. Re-pin mcp_ui when 0.13.0 ships.
- `rows:` previews membership. Omit it in the widget. The widget fills the menu from `list_lists` `records`.
- Tool names come from `RecordingStudioLists::McpCopy::PUBLIC_TOOL_NAMES`. The host widget registers them.
- Adds still go through `RecordingStudio::Lists.add`. Cross-root, self, and list-item rejections stay in that service. This release adds no access checks and no position column.
- Attribute names are in `RecordingStudioLists::AddToListMcp::Attributes`. Development Gemfiles pin `recording_studio_mcp_ui` `v0.12.0` and do not load it. The gemspec does not depend on it.

### Upgrade Steps

Pin `v0.17.0`. No migration is required. Web callers stay the same.

## Upgrading To 0.16.0

No database migration is needed.

### What Changed

- `GET /lists` (`list_lists`) accepts an optional `recording_id`.
- When `recording_id` is present, each list row includes `contains`.
- `contains` is true when the list already has that record, false when it does not, and null when the caller can view the list but cannot change it.
- The record must be in this API scope and in the same workspace as the parent. A list, a list item, or a record from another workspace is rejected. An unknown id is not found.
- Without `recording_id`, `contains` is omitted.
- `RecordingStudio::Lists.member_list_ids` is the same lookup the add-to-list menu uses.
- Development and dummy Gemfiles pin `recording_studio_api` `v1.27.0` (`~> 1.27`). The gemspec does not depend on it.
- The dummy public API `root_type` is `Workspace`. That binding is required from `recording_studio_api` 1.26.0. A workspace key is a public key. It cannot call the operations API.

### Upgrade Steps

Pin `v0.16.0`. No migration is required. Callers that omit `recording_id` stay the same.

Hosts that publish list OpenAPI need `recording_studio_api` `>= 1.27.0` and `< 2`. From that release, a declared 200 schema replaces the record schema. `list_items` and `list_addable` then document `records` only. `contains` stays on the `list_lists` record schema.

## Upgrading To 0.15.3

No database migration is needed.

### What Changed

- `list_add` and `list_remove` document the list they return. Fields are `id`, `type`, `parent_id`, `root_id`, `created_at`, `updated_at`, `name`, and `description`.
- `list_items` and `list_addable` document `records`. Each row has `id` and `type`.
- `list_addable` stays on the operations API. Response bodies are unchanged.
- The repo lockfiles pin `websocket-driver` 0.9.2. The gemspec does not depend on it. Hosts that bundle Rails resolve that gem themselves.

### Upgrade Steps

Pin `v0.15.3`. No migration is required. Callers stay the same.

## Upgrading To 0.15.2

No database migration is needed.

### What Changed

- `RecordingStudio::Lists.items` preloads `:recordable` on the target recordings it returns.
- The list page reads that recordable for each item. The preload is one query per recordable type instead of one query per item.
- The method still returns the same recordings, in the same order.

### Upgrade Steps

Pin `v0.15.2`. No migration is required. Callers of `Lists.items` stay the same.

## Upgrading To 0.15.1

No database migration is needed.

### What Changed

- `list_lists` (the List index operation) treats `parent_id` as optional.
- A blank `parent_id` uses the connected workspace (`context.root_recording`) and still looks that id up in `context.scoped_recordings`.
- Passing `parent_id` still looks up that parent in scope and returns not found when it is outside scope.
- `create_list` still requires `parent_id`.

### Upgrade Steps

Pin `v0.15.1`. Callers of `list_lists` can omit `parent_id`. No migration is required.

## Upgrading To 0.15.0

No database migration is needed.

### What Changed

- When Recording Studio Admin and Recording Studio Metrics are loaded, this gem registers a site Admin section named `lists`.
- The section shows list totals, list item totals, compact lines for the last 4 weeks, and a List activity screen.
- Hosts that allowlist admin sections add `section :lists`.

### Upgrade Steps

Pin `v0.15.0`. Add `section :lists` on admin roots that use a section allowlist. No migration is required.

## Upgrading To 0.14.0

No database migration is needed.

### What Changed

- This gem no longer registers Lists on the API named `operations` at boot. Public list API and public MCP tools are unchanged.
- `RecordingStudioLists::McpCopy.tool_names[:operations]` is the four list metric catalog names. Include those on the operations MCP server. Do not include list CRUD tools there.
- `list_addable` is not registered unless the host calls `RecordingStudioLists::Api.register_api(:operations)`.
- When Recording Studio Metrics is loaded, this gem registers `lists.total`, `lists.over_time`, `list_items.total`, and `list_items.over_time`. MCP catalog names are `lists-total`, `lists-over_time`, `list_items-total`, and `list_items-over_time`. The host still calls `RecordingStudioMetrics::Api.register!(api: :operations)`. Metrics are staff-only: the operations grant must hold `:view` on the Admin access recording. They deny when Admin is not loaded. Metrics and MCP stay optional.

### Upgrade Steps

Pin `v0.14.0`. Remove list CRUD tool names from the operations MCP server. Keep the public list tools on the public server. Include `tool_names[:operations]` for the list metric catalog. No migration is required.

## Upgrading To 0.13.1

No database migration is needed.

### What Changed

- When Recording Studio MCP is loaded, this gem registers named tools for workspace lists.
- Public tools: `list_lists`, `show_list`, `create_list`, `update_list`, `delete_list`, `add_to_list`, `remove_from_list`, `list_list_members`.
- Operations also includes `list_addable`.
- Membership listing is `list_list_members` so it does not clash with Presskits `list_items`.
- Trash and access grants stay on Trashable and Accessible.

### Upgrade Steps

Pin `v0.13.1`. Include the public tool names on the public MCP server and the operations names on the operations server. MCP is optional. No migration is required.

## Upgrading To 0.13.0

No database migration is needed.

### What Changed

- The gem requires Flatpack `>= 0.2.0`. Development and dummy apps pin tag `v0.2.0`.
- Add to list renders the check with `FlatPack::Shared::IconComponent` for every list name. The icon stays in the row. `hidden` marks a list that does not contain the recording.
- The dummy importmap no longer pins `flat_pack/heroicons`.

### Upgrade Steps

Upgrade `flat_pack` to `0.2.0` at the same time as this gem. Remove a host pin for `flat_pack/heroicons`. No migration is required.

## Upgrading To 0.12.0

No database migration is needed.

### What Changed

- The public API no longer registers `list_addable` (List addable records).
- MCP tools generated from the public API lose that action.
- Add to list still accepts `recording_id`. Pass an id you already have.
- The API named `operations` still registers `list_addable`.

### Upgrade Steps

Stop calling `list_addable` on the public API. No migration is required.

## Upgrading To 0.11.3

Host apps MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations.

### What Changed

- Development and dummy apps pin Recording Studio `v7.7.2`, Flatpack `v0.1.379`, Accessible `v0.54.1`, Orderable `v0.11.1`, Admin `v2.19.1`, API `v1.17.1`, Icons `v0.4.2`, Logs `v0.8.2`, Moveable `v6.0.3`, Trashable `v1.2.3`, and Metrics `v0.9.2`. The dummy also pins Cache `v0.7.1` and Root Switchable `v0.16.1`.
- `view_component` is `~> 4.19`. Dummy `simplecov` is `~> 0.22`.
- There is no lists migration.
- The dummy adds `config/recording_studio_api.yml` with `shared: {}` and owner columns on API clients. The dummy does not include the Recording Studio 7.4, 7.5, or 7.7 migrations.

### Upgrade Steps

Host apps MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations. Pin `v0.11.3`.

Hosts that use Recording Studio API copy `20261117000024_add_owner_to_recording_studio_api_api_clients`, set `owner` on each API client, and add `config/recording_studio_api.yml`.

## Upgrading To 0.11.2

No migration is needed.

### What Changed

- MCP and OpenAPI membership titles are Add to list, Remove from list, List items, and List addable records.
- Descriptions that name those tools use the same titles. Paths and fields are unchanged. The registration tag stays Lists. Published operations stay on the List tag.

### Upgrade Steps

No migration is required. Point clients at those titles.

## Upgrading To 0.11.1

No migration is needed.

### What Changed

- List tool descriptions say what the call does, when to use it, where ids come from, and what comes back.
- Delete copy says the list and its membership rows are removed and the records that were on the list stay.

### Upgrade Steps

No migration is required.

## Upgrading To 0.9.5

No migration is needed.

### What Changed

- Index and show lists use FlatPack List `spacing: :none` instead of a Tailwind important `space-y-0` class.
- Development apps pin Flatpack `v0.1.341`. The gemspec requires `flat_pack >= 0.1.341`.
- Root and dummy lockfiles update `nokogiri` to `1.19.7` and `rails-html-sanitizer` to `>= 1.7.2`.

### Upgrade Steps

No migration is required. If you replaced those templates, pass `spacing: :none` on the List and drop `class: "!space-y-0"`. Hosts need Flatpack `>= 0.1.341` (List `spacing: :none` first tagged in v0.1.341). Dummy and development Gemfiles pin tag `v0.1.341`. Root and dummy lockfiles pin `nokogiri` `1.19.7` and `rails-html-sanitizer` `>= 1.7.2`.

## Upgrading To 0.9.4

No migration is needed.

### What Changed

- Index, new, edit, and show use `FlatPack::Stack` with `gap: :lg` for the page body.
- Index and show list rows use List `align: :center` instead of a Tailwind important `items-center` class.

### Upgrade Steps

No migration is required. If you replaced those templates, switch the outer wrapper to Stack and set `align: :center` on the List.

## Upgrading To 0.9.3

No migration is needed.

### What Changed

- The add-to-list menu uses Flatpack 0.1.331 Dropdown host hooks: `menu_class`, `menu_attributes`, `icon_position: :end`, `keep_open: true`, and `menu_form` for the name field.
- The panel is `role="dialog"` because it contains a form. List names stay open after a click. The check still sits on the trailing edge of the name.
- Development apps pin Flatpack `v0.1.331`. The gemspec requires `flat_pack >= 0.1.331`.
- The add-to-list panel is now `role=dialog` instead of `role=menu` (accessibility change from the FlatPack kit).

### Upgrade Steps

No migration is required. Hosts that render `recording_studio_add_to_list` need Flatpack `>= 0.1.331`. Dummy and development Gemfiles pin tag `v0.1.331`. If you replaced `_add_to_list.html.erb`, stop moving the create form into `[role=menu]` and stop using `[&>svg]:order-last`. Rebuild host Tailwind so `min-w-[18rem]` and `ms-auto` exist if the host did not already use them. Reload kit JavaScript.

## Upgrading To 0.9.2

No migration is needed.

### What Changed

- SimpleCov output under `coverage/` and `test/dummy/coverage/` is no longer tracked. Both paths are gitignored.
- README and these notes match the install generator default mount (`/recording_studio_lists`) and the development Flatpack pin (`v0.1.329`). This gem still has no `flat_pack` gemspec dependency.

### Upgrade Steps

No migration is required. No host code change is required.

## Upgrading To 0.9.1

No migration is needed.

### What Changed

- Development apps pin Flatpack `v0.1.329`. The dummy app no longer prepends PageNav or Card shims.
- Dummy/dev sibling pins: Root Switchable `v0.10.0`, Cache `v0.5.1`, Accessible `v0.21.0`, Metrics `v0.6.1`, Trashable `v0.11.3` (`require: false`). Recording Studio stays `v6.1.0`.
- This gem still has no `flat_pack` gemspec dependency. Recording Studio 6.1 requires `flat_pack >= 0.1.315`.

### Upgrade Steps

No migration is required. Dummy and development Gemfiles pin Flatpack tag `v0.1.329`. Delete dummy PageNav and Card prepends that mapped `anchor_url` / `anchor_label` and dropped `style:`. Hosts that still compile against Flatpack `0.1.315` can keep that pin.

## Upgrading To 0.9.0

No migration is needed.

### What Changed

- List screens use `recording_studio/default_layout` unless you set a layout.
- `RecordingStudioLists.configuration.layout` is checked first. `nil` uses `RecordingStudio.configuration.layout`, then `"recording_studio/default_layout"`.
- Accepted values are `nil`, `false`, a layout name, and a callable that takes `controller:` as a keyword. `false` skips the layout. A blank name or a positional callable raises `ArgumentError`.
- The lists controller no longer includes `RecordingStudio::UsesDefaultLayout`.
- Page titles come from `content_for(:title)` and `content_for(:subtitle)`. Do not also render `FlatPack::PageTitle` on these screens.
- Delete list is an Actions menu on each index row. The menu item says Delete list and posts to the list. Edit list sits above it and opens the edit form. The list page does not render a delete control. Item remove stays on the row. A member name is a link when the host can route that recordable or recording. Otherwise the name is plain text.
- The new-list button sits in the page body, under the title. The index does not call `register_page_nav` for it.
- `RecordingStudio::Lists.update(list, name:, description: nil, actor: nil)` revises the list. The recording id stays. A new list snapshot and an `updated` event are stored. A blank name raises `BlankName` and writes nothing. A missing list or another recordable raises `InvalidList`. Omit `description`, or pass a blank one, and the description is cleared.
- Requires Recording Studio `~> 6.1` (development pin `v6.1.0`). Development Flatpack pin is `v0.1.329`. This gem has no `flat_pack` gemspec dependency; Recording Studio 6.1 requires `flat_pack >= 0.1.315`.
- Filled list index and show use `FlatPack::Card` with `border: :default`. A host that compiles Tailwind must scan the installed Flatpack gem so `border`, the card background, the card padding, and the card radius utilities are in the built CSS. The rounded theme's theme border width is 0, so leaving the card border unset draws no edge.

### Upgrade Steps

No migration is required. Pin Recording Studio `~> 6.1`. Development Flatpack is `v0.1.329`. Set `config.layout` only when the default cascade is wrong.

```ruby
RecordingStudioLists.configure do |config|
  config.layout = "application"
end
```

Published Orderable, Accessible, Trashable, Root Switchable, Metrics, and Cache tags still require Recording Studio below 5. This gem's development Gemfiles widen that requirement while Bundler loads gemspecs. The dummy app defines `RecordingStudio::UsesDefaultLayout` so Orderable and Trashable can eager-load. List screens and the host controller do not include it. Host apps need addon releases that allow Recording Studio 6.1.0 before they can install this version next to those tags.

## Upgrading To 0.8.0

No migration is needed.

### What Changed

- `recording_studio_add_to_list` accepts `icon_only:` and `round:`.
- A blank `text:` on an icon-only trigger uses
  `recording_studio.lists.add_to_list.icon_only`.
- `show_chevron` is omitted unless the caller sets it. Dropdown then shows the
  chevron on a labeled trigger and hides it on an icon-only trigger.

### Upgrade Steps

No migration is required. A labeled trigger keeps its markup. Hosts that pass
`icon_only:` or `round:` need Flatpack >= 0.1.276.

## Upgrading To 0.7.0

This is a non-breaking upgrade for English hosts. Rendered English interface
text, flash notices, and error messages stay byte-identical to 0.6.0 / main.

### What Changed

- Call sites use `RecordingStudio.t` / `RecordingStudioLists::Copy.t` instead of
  plain `t` / `I18n.t` with hand-copied English `default:` values.
- The engine registers `config/locales/en.yml` with
  `RecordingStudio::Translation.register_shipped_english` at boot so missing
  active-locale keys still show gem English after the loaded `:en` backend is
  pruned.
- Requires Recording Studio `~> 4.7` (dummy pin `v4.7.0`).
- Fallback comes from the loaded English, host overrides included.
- Only this gem's `recording_studio.lists.*` keys use `RecordingStudio.t`;
  host or other-namespace keys stay on `I18n.t` with main's `default:`.
- A plain `default:` with no interpolation is returned as a plain
  (non-html_safe) String, so views will escape it. Interpolating caller
  `default:` on a missing `_html` key is stricter than view `t` (args escaped,
  result html_safe).

### Upgrade Steps

No migration is required. English hosts need no change beyond pinning
Recording Studio `~> 4.7`. Host overrides still belong under
`recording_studio.lists` in the host's `config/locales`.

## Upgrading To 0.6.0

List item order moves from a lists-owned `position` column to Recording Studio
Orderable on the child recording.

### What Changed

- `RecordingStudio::Lists::List` includes
  `RecordingStudio::Capabilities::Orderable.to(allows: ["RecordingStudio::Lists::ListItem"])`.
- `RecordingStudio::Lists.add` writes `max + 1` onto
  `recording_studio_orderable_position` only. It does not call Orderable
  `append!` / reorder, so it does not renumber siblings, log `reordered`, or
  enforce Orderable's reorder access check (same as main).
- `RecordingStudio::Lists.items` (and internal membership reads) use
  `recording_studio_orderable_children`.
- `recording_studio_list_items.position` and
  `recording_studio_list_items_position_check` are removed.

### Data Migration And Rollback

Migration `MoveListItemPositionsToOrderable`:

1. Requires `recording_studio_recordings.recording_studio_orderable_position`
   (install Orderable migrations first).
2. **up:** per parent, set `recording_studio_orderable_position` to
   `ROW_NUMBER()` ordered by `COALESCE(list_items.position, 0), recordings.id`
   (main's read order for ties and nulls), then drop the check constraint and
   `position` column.
3. **down:** re-add `position` (nullable), renumber each list's items to
   contiguous 1-based `position` values from the current Orderable order
   (`ROW_NUMBER` by `recording_studio_orderable_position`, `created_at`, `id`),
   set any remaining nulls to `1`, make the column non-null, and restore
   `recording_studio_list_items_position_check` (`position >= 1`). Exact
   integers may differ from pre-upgrade values; relative order is preserved.

### Upgrade Steps

1. Add `recording_studio_orderable` (`~> 0.3`; GitHub tag `v0.3.1`).
2. `bin/rails generate recording_studio_orderable:migrations`
3. `bin/rails generate recording_studio_lists:migrations`
4. `bin/rails db:migrate`
5. Stop reading `list_item.position`; use Orderable on the recording instead.

Public `RecordingStudio::Lists` methods keep the same signatures and return
membership in the same order.

## Upgrading To 0.5.0

This is a non-breaking upgrade for English hosts. Rendered English interface
text, flash notices, and error messages stay byte-identical to 0.4.0 / main.

### What Changed

- Controller flashes and list error alerts / JSON / blank-name form errors
  resolve through Rails I18n under `recording_studio.lists` at the render site,
  with English `default:` values.
- Public error classes keep main's literal English default messages.
  `#message` stays English; the controller maps exception class → locale key.
  The missing-root path still raises `ParentNotAllowed` with main's literal
  `"Choose a place for this list first."` and swaps that literal at the flash
  site.
- `recording_studio_add_to_list` keeps main's
  `text: I18n.t("recording_studio.lists.add_to_list.trigger")` and adds
  English `default: "Add to list"`. Pass `text:` from the host when needed.
- Add-to-list Stimulus errors use `data-blank-name` and `data-save-failed` on
  the create form; JS keeps English fallbacks if those attributes are absent.
- Recordable labels stay English on `recording_studio_recordable` (class-load
  DSL). Catalog keys under `recording_studio.lists.recordables.*` are available
  for host render sites; the gem does not translate inside model methods.

Left untranslated on purpose: list names and descriptions (user data),
generator CLI text, developer-facing ArgumentErrors / logs, icon/style tokens,
and the add-to-list row template placeholder `Name` (replaced by JavaScript
when a list is created). Admin column headers stay English (none ship here).

This gem never shipped a top-level `recording_studio_lists.*` locale
namespace. Host overrides belong under `recording_studio.lists`.

### Upgrade Steps

No migration is required. English hosts need no change. To override or add
another language, set the `recording_studio.lists` keys in the host's
`config/locales`. Translate at render call sites.

## Upgrading To 0.4.0

This is a non-breaking upgrade. Rendered English interface text is unchanged.
Callers that pass their own `text:` (or other labels) to
`recording_studio_add_to_list` keep working.

### What Changed

- Static copy in the gem's own lists views and add-to-list partial uses Rails
  I18n keys under `recording_studio.lists`.
- The gem ships English only in `config/locales/en.yml` (Rails engines load
  that path by default). There is no dependency on
  `recording_studio_internationalization`.

Left untranslated on purpose: list names and descriptions, flash notices and
alerts from the controller, JS client error strings, icon/style tokens, the
add-to-list row template placeholder `Name` (replaced by JavaScript), and
dummy app views.

This gem never shipped a top-level `recording_studio_lists.*` locale
namespace. There is nothing to deprecate or keep in parallel. Host overrides
belong under `recording_studio.lists`.

### Upgrade Steps

No migration is required. English hosts need no change. To override or add
another language, set the `recording_studio.lists` keys in the host's
`config/locales`.

## Current Requirements

- Ruby 3.3 or newer
- Rails 8.1 or newer
- Recording Studio `~> 6.1` (gemspec; development GitHub tag `v6.1.0`)
- Orderable `~> 0.3` (dummy GitHub tag `v0.3.1`)
- Accessible dummy tag `v0.21.0`, Trashable dummy tag `v0.11.3` (`require: false`), Root Switchable dummy tag `v0.10.0`, Metrics dummy tag `v0.6.1`, and Cache dummy tag `v0.5.1`
- Flatpack `>= 0.1.341` (gemspec; development GitHub tag `v0.1.341`)
- Published sibling tags still require Recording Studio below 5. The development Gemfiles widen that requirement at resolve time. Hosts need addon releases that allow 6.1.0.
- Public RubyGems and GitHub access for dependency installation

## Verification

Install both bundles and run the complete gem and dummy app test path:

```bash
bundle install
BUNDLE_GEMFILE=test/dummy/Gemfile bundle install
bundle exec rake test:all
```

Run the dummy app from its directory for browser verification:

```bash
cd test/dummy
bin/dev
```

Use the [FlatPack repository](https://github.com/bowerbird-app/flatpack) and the live FlatPack demo linked from the top-level README for current component documentation.
