# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.26.0] - 2026-12-31

### Changed

* Development and dummy Gemfiles pin Recording Studio `v7.17.0`, Flatpack `v0.5.42`, Orderable `v0.13.0`, Accessible `v0.71.0` (`~> 0.71`), Trashable `v1.4.0`, Metrics `v0.12.0`, MCP UI `v0.16.0`, Admin `v2.34.1` (`~> 2.34`), API `v1.33.0` (`~> 1.33`), Icons `v0.6.0` (`~> 0.6`), Logs `v0.10.0` (`~> 0.10`), and Moveable `v6.2.0`. The dummy also pins Root Switchable `v0.23.0` (`~> 0.23`) and Cache `v0.11.0` (`~> 0.11`).
* Gemspec runtime floors are unchanged. Hosts that install this gem keep the same dependency ranges. Development and dummy apps resolve the new GitHub tags.
* Dummy `simplecov` moves from `~> 0.22` to `~> 1.3` so the patched 1.3.3 release can resolve.
* Dummy `ApplicationController` includes `RecordingStudio::LayoutHelper` so the default layout can read slots with `recording_studio_layout_content`.
* Security: lockfile-only dependency updates (nokogiri 1.19.7 → 1.20.0, puma 8.1.2 → 8.2.1, rdoc 8.1.0 → 8.2.0, simplecov 0.22.0 → 1.3.3; dummy also bootsnap 1.19.0 → 1.27.1 and kamal 2.9.0 → 2.13.0).

### Upgrade notes

- Pin `v0.26.0`. No database migration is required.
- Hosts that copy the dummy or development GitHub tags should move those pins with this release.
- Hosts on API `>= 1.26` still need `config.root_type`. The dummy public API `root_type` stays `Workspace`.
- Hosts that render `recording_studio/default_layout` without calling `recording_studio_layout` need `helper RecordingStudio::LayoutHelper`.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0260).

## [0.25.1] - 2026-12-22

### Added

* `RecordingStudioLists.configuration.target_readable` decides whether a recording may be added to a list. The default is Accessible `:view` on that recording. When `actor:` is omitted, add and items use `Current.actor` if it is defined. With no actor, add rejects a different workspace (`DifferentRoot`) and items return only same-workspace members. Hosts can replace the hook with a published-visibility check. The gem does not depend on Presskits, Publishable, or Users.
* `recording_studio_add_to_list` accepts `presentation: :modal` and `sign_in_url:`. Modal mode paints a heart and an empty Flatpack modal with no auth check and no Turbo Frame `src`, so cached pages and embeds emit the same HTML for anonymous and signed-in visitors. Opening the heart loads `GET /lists/add_to_list_modal`.
* Signed-out modal visitors see a Sign in button when `sign_in_url` is a safe relative path or a same-host `http`/`https` URL. The button uses `target="_blank"` and `rel="noopener noreferrer"`. An absent or unsafe URL leaves the prompt without a button. Signed-out `GET /lists/add_to_list_modal` does not look up `recording_id`. Signed-in `GET /lists/add_to_list_modal`, `POST /lists`, `POST /lists/:id/items`, `list_add`, and list index `recording_id` treat an unreadable `recording_id` the same as a missing one.
* `RecordingStudio::Lists.items(list, actor:)` hides items the viewer cannot read.

### Changed

* `RecordingStudio::Lists.add` no longer rejects a target from another workspace. It still rejects the list itself, a list item, and a target that fails `target_readable`.
* `GET /lists/add_to_list_menu` no longer requires the target to live under the same root as the menu parent. It still loads lists under that parent, and create still uses the signed-in actor's current workspace.
* List add, remove, and create still need Accessible `:edit` on the list and on the current workspace.

### Upgrade notes

- Pin `v0.25.1`. No database migration is required.
- Web callers of `recording_studio_add_to_list` stay on `presentation: :dropdown` unless they pass `presentation: :modal`.
- Hosts that save published records from another workspace should set `config.target_readable`.
- `GET /lists/add_to_list_modal` is new. Hosts that copied `_add_to_list.html.erb` are unchanged for dropdown mode.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0251).

## [0.25.0] - 2026-12-22

### Changed

* Index rows are list names. List is a registered page action. On the full page it opens `/lists/new`. Inside a modal it pushes `/lists/new` in that modal.
* Edit and Delete are registered page actions on the list page, on the full page and in a modal header. Delete sits under More and sends `DELETE`. A view-only actor can still open the list and does not see those controls. Delete in a modal header stays in that modal and returns to the lists index.
* Item remove on the list page is a trash button. The first click shows Confirm and Cancel. Confirm removes the item.
* The gemspec requires `flat_pack >= 0.3.14`. Development and dummy apps pin Flatpack `v0.5.26`.

### Upgrade notes

- No database migration is required.
- Hosts need `flat_pack >= 0.3.14`. Modal screens use `page_nav: true` so registered actions render in the header. The default layout draws the same registered actions on the full page.
- Hosts that replaced the list views keep those overrides. The gem views are the ones that register List, Edit, and Delete. The list show view uses a trash button for item remove.
- On the full page, List opens `/lists/new`. The `new-list` dialog, `/lists/new` on its own, and `X-Lists-Menu: 1` stay available.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0250).

## [0.24.1] - 2026-12-21


### Changed

* Add to list looks up accessible lists and membership once per request, then reuses that result for every heart on the page. Creating, renaming, adding, removing, or deleting a list clears that request state.
* Hosts that render several hearts can call `recording_studio_preload_add_to_list` so membership for those recordings loads in one query.
* The web add-to-list menu loads in a lazy Turbo Frame when the dropdown opens. The first paint is the same trigger as before.

### Upgrade notes

- Pin `v0.24.1`. No database migration is required.
- Web callers of `recording_studio_add_to_list` stay the same. The menu body now arrives from `GET /lists/add_to_list_menu`.
- Hosts that copied `_add_to_list.html.erb` should keep the trigger on the page and load the list rows through that frame.
- Hosts that render a grid of hearts can call `recording_studio_preload_add_to_list(recordings)` before the loop.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0241).

## [0.24.0] - 2026-12-19

### Added

* The lists index, new list form, list page, and edit form render inside a Flatpack navigable modal. A request whose `Turbo-Frame` header is `<modal id>-screen` returns that screen in the frame. Links between those screens stay in the frame.

### Changed

* The full-page index still opens List in the `new-list` dialog. A save there still closes the dialog and updates the index. The same save inside a different modal stays in that modal.
* Inside a modal, Edit list and Delete list sit on the row. The full page still uses the Actions menu. Flatpack draws that menu outside the modal, so a link there would leave the frame.
* On the list page inside a modal, the description and item count render in the screen body. Flatpack 0.2.27 modal screens have a title and no subtitle slot. A member name leaves the modal and opens that record on the full page.

### Upgrade notes

- Pin `v0.24.0`. No database migration is required.
- The Flatpack floor stays `flat_pack >= 0.2.27`.
- Hosts that replaced the list views keep those overrides. The gem views are the ones that detect the modal frame.
- `POST /lists` without a modal frame, and `POST /lists` with `X-Lists-Menu: 1`, behave as before.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0240).

## [0.23.0] - 2026-12-16

### Changed

* List on the lists index opens the new-list form in a dialog. `/lists/new` still renders the full page, and a successful full-page create still redirects. `X-Lists-Menu` create still returns JSON.
* A blank name submitted from the dialog stays in the dialog with "Name can't be blank." A saved list closes the dialog, shows "List created.", and the new name is on the index.
* Create list starts in the default button style. After a field changes it turns primary. The same form does this on the dialog and on `/lists/new`.
* The gemspec requires `flat_pack >= 0.2.27`. Development and dummy apps pin Flatpack `v0.2.27`.

### Upgrade notes

- Pin `v0.23.0`. No database migration is required.
- Hosts need `flat_pack >= 0.2.27`. The dialog close stream is not in older Flatpack releases.
- Hosts that replaced `lists/index` or `lists/new` keep their own screens. The gem views are the ones that open the dialog.
- `POST /lists` without the dialog frame, and `POST /lists` with `X-Lists-Menu: 1`, behave as before.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0230).

## [0.22.0] - 2026-12-16

### Changed

* Development and dummy Gemfiles pin `recording_studio_api` `v1.31.0` (`~> 1.31`). List `name` and `description` types live on `output_keys`. `contains` and `editable` declare `type: "boolean"` on the field. The gemspec does not depend on the API gem.

### Upgrade notes

- Pin `v0.22.0`. No database migration is required.
- Hosts that load Recording Studio API with this gem need `recording_studio_api` `>= 1.31.0` and `< 2`.
- Create and update input stays on `details_schema`. Response types are no longer read from a field `openapi` hash.

## [0.21.2] - 2026-12-11

### Fixed

* The add-to-list name field stretches with the menu. A long list name no longer leaves the Name input at its intrinsic width. Save stays a compact button at the start of that stack.

### Upgrade notes

- Pin `v0.21.2`. No database migration is required.
- Web callers of `recording_studio_add_to_list` stay the same. No widget rebuild.
- Hosts that copied `_add_to_list.html.erb` should lay the create form out with `FlatPack::Stack` (`gap: :sm`, `align: :stretch`) and keep Save in a nested stack with `align: :start`.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0212).

## [0.21.1] - 2026-12-10

### Changed

* MCP add-to-list reads `recording_id` from `window.mcpUI.data().list_recording_id` when that is a non-empty string, then from `window.mcpUI.data().id`, then from the Stimulus value when that value is not the kit placeholder `$record.id`. Host gems may set optional `list_recording_id` when the card's `id` is not the recording a list should hold. Lists does not resolve that id on the server.

### Upgrade notes

- Pin `v0.21.1`. No database migration is required.
- Hosts must regenerate the widget bundle (`recording_studio_mcp_ui:widgets:entrypoint`, then esbuild).
- Optional: put `list_recording_id` on the widget's `mcpUI.data()` when `id` is not the list member.
- Web callers of `recording_studio_add_to_list` stay the same.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0211).

## [0.21.0] - 2026-12-10

### Changed

* Breaking: `remove_from_list` / `list_remove` / `RecordingStudio::Lists.remove` reject a record that is not on the list. The error is `RecordingStudio::Lists::NotOnList` ("That isn't on this list."), the same invalid-input mapping as a missing target. A successful remove still returns `contains: false`.

### Upgrade notes

- Pin `v0.21.0`. No database migration is required.
- Callers must handle `RecordingStudio::Lists::NotOnList`. A missing member is no longer success. MCP add-to-list already rolls a check back on a rejected remove.
- Web callers of `recording_studio_add_to_list` stay the same.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0210).

## [0.20.4] - 2026-12-10

### Changed

* MCP add-to-list flips a row's check as soon as you press it, then calls `add_to_list` or `remove_from_list`. A rejected call, an error result (`isError` or an error payload), or `mcp-ui:form-error` rolls that check back and uses the existing error line. Success still refreshes from `list_lists`. The open menu stays open. The pressed row is disabled until the call settles.
* MCP add-to-list preloads lists on connect (and paints `window.mcpUI.data().lists` when that array is present), then still refreshes `list_lists` when the menu opens. A first open with no preload shows "Looking for lists…" instead of "No lists yet."
* MCP add-to-list registers `recording-studio-lists--add-to-list` with `RecordingStudio::MCP_UI.register_controller` when mcp_ui is loaded. The gemspec requires `recording_studio_mcp_ui` `>= 0.15.2`.

### Upgrade notes

- Pin `v0.20.4`. No database migration is required.
- Web callers of `recording_studio_add_to_list` stay the same.
- Pin mcp_ui `>= 0.15.2`. Hosts regenerate the widget bundle (`recording_studio_mcp_ui:widgets:entrypoint`, then esbuild). Optional: put `lists` (`id`, `name`, `contains`, `editable`) on the widget's initial `mcpUI.data()` to paint rows before `list_lists` returns.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0204).

## [0.20.3] - 2026-12-10

### Fixed

* MCP add-to-list treats a row as checked only when `list_lists` returns `contains: true`. A later refresh with the same lists still updates the check, so a stale mark cannot linger after an add that did not persist. Nested `{ result: { records } }` payloads still paint. Membership lookup skips trashed list items, matching the web list.

### Upgrade notes

- Pin `v0.20.3`. No database migration is required.
- Web callers of `recording_studio_add_to_list` stay the same.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0203).

## [0.20.2] - 2026-12-10

### Fixed

* MCP add-to-list keeps the open FlatPack menu open when `list_lists` returns `contains` and `editable`. The card updates existing rows in place (check, disabled state, and membership form) and only inserts or removes a node when a list appears or disappears. It skips the pass when nothing changed. Replacing every row was dropping the focused item, and FlatPack's dropdown then closed on `focusout`.

### Upgrade notes

- Pin `v0.20.2`. No database migration is required.
- Web callers of `recording_studio_add_to_list` stay the same.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0202).

## [0.20.1] - 2026-12-10

### Fixed

* MCP add-to-list binds each heart to its own menu by a unique panel id written in the partial and resolved with `document.getElementById`. That lookup still works after FlatPack moves the panel to `document.body` on open. Lists load when the dropdown opens, not in `connect()`. The kit still writes `data-recording-studio-lists--add-to-list-recording-id-value="$record.id"`. The controller sends `window.mcpUI.data().id` for that placeholder, not the literal string. `data-mcp-skip` stays on the component root and the menu panel, not on the FlatPack trigger. MCP UI documents skip on those two nodes so boot ignores bind and document click delegation. Skip does not call `preventDefault`, and skip on the trigger is not required for FlatPack's toggle. MCP "New list" is a button, not `href="#"`. MCP create calls `create_list`, then `add_to_list` with the new list id and that recording id, then redraws from `list_lists` so the new row is checked. If add fails, the list stays, the error line shows the failure, and the create panel stays open. Web create from the menu already adds through `RecordingStudio::Lists.add`.

### Upgrade notes

- Pin `v0.20.1`. No database migration is required.
- Web callers of `recording_studio_add_to_list` stay the same.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0201).

## [0.20.0] - 2026-12-09

### Changed

* MCP add-to-list uses the same markup and `recording-studio-lists--add-to-list` Stimulus controller as web. Card mode is a server-rendered `mcp` Stimulus value. The controller calls `window.mcpUI.callTool` for `list_lists`, `add_to_list`, `remove_from_list`, and `create_list`, then redraws from `list_lists`. `data-mcp-skip` sits on the component root and the menu panel. Declarative `data-mcp-*` picker markup and `RecordingStudioLists::AddToListMcp` are gone. Web mode is unchanged.
* `list_lists` with `recording_id` adds `editable` on each list. It is true when AccessibleLists `:edit` includes that list, the same lookup add and remove already use. False means view only. The card paints those rows from the FlatPack disabled item template and does not call add or remove. Leave `recording_id` out and `editable` is omitted.
* The card trigger heart is solid when any `list_lists` row has `contains: true`, and outline when none do. Add, remove, and create refresh that from `list_lists`.

### Upgrade notes

- Pin `v0.20.0`. No database migration is required.
- This is a breaking change for MCP-mode hosts. Register `recording-studio-lists--add-to-list` in the host widget bundle. Pin mcp_ui `>= 0.14.0`. Remove any use of `RecordingStudioLists::AddToListMcp`.
- Web callers of `recording_studio_add_to_list` stay the same.
- Card hosts should treat `editable: false` as an unpressable row. Do not infer view-only from `contains`.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0200).

## [0.19.1] - 2026-12-09

### Fixed

* `list_lists` with `recording_id` returns `contains` as true or false on every list, including lists the caller can view but cannot change. mcp_ui pressed state reads that boolean after a `list_lists` refresh, so a check stays after `add_to_list`. Add and remove still require `:edit`. A view-only row still has no add or remove call.
* MCP create-list sets `data-mcp-reset-on-success` on the create form so mcp_ui can clear the name field and close the "+ List" details after a successful create. mcp_ui has not shipped that attribute yet. Web mode is unchanged.

### Upgrade notes

- Pin `v0.19.1`. No database migration is required.
- Clients that treated `contains` null as "view only" should use a real boolean for membership and keep relying on a missing add or remove call for a view-only row.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0191).

## [0.19.0] - 2026-12-08

### Added

* `list_add` / `add_to_list` returns `contains: true` on the list payload. `list_remove` / `remove_from_list` returns `contains: false`. MCP picker rows can set pressed from that boolean without waiting for a `list_lists` refresh. `contains: null` is unchanged on `list_lists` when the caller can view the list but cannot change it.
* MCP add-to-list hides the create form behind a closed native `<details>` / `<summary>` "+ List" row. It does not use `data-mcp-form` reveal. Web mode is unchanged.

### Upgrade notes

- Pin `v0.19.0`. No database migration is required.
- This is not a breaking change. Clients that ignore `contains` on add and remove keep working.
- MCP mode still loads `list_lists` with `recording_id` from `$record.id` on the menu panel.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0190).

## [0.18.2] - 2026-12-08

### Fixed

* MCP add-to-list puts `data-mcp-load`, `data-mcp-args`, and `data-mcp-region` on the FlatPack menu panel. The records template, rows, and create form stay inside that panel when it moves to `document.body`, so `list_lists` refresh can redraw the open menu. The heart still uses `data-mcp-pressed-any` for that region. Web mode is unchanged.
* MCP row checks use `data-mcp-pressed-show="on"` and no longer set `hidden`. mcp_ui 0.13.0 shows the check when the row is pressed. Web mode still hides the check until the record is on that list.

### Upgrade notes

- Pin `v0.18.2`. No database migration is required.
- MCP mode still needs mcp_ui `0.13.0`. Hosts that wrap this menu do not need to change callers.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0182).

## [0.18.1] - 2026-12-08

### Fixed

* `create_list` no longer requires `parent_id`. When it is omitted or blank, the parent is the connected workspace from `context.root_recording`, resolved through the same helper as `list_lists` (`connected_parent_recording`). Passing `parent_id` is unchanged. A parent outside this API scope is still not found.
* MCP mode `create_list` no longer sends a hidden `$record.root_id` `parent_id`. Press kit records with no `root_id` can create a list under the connected workspace. Web mode is unchanged.

### Upgrade notes

- Pin `v0.18.1`. No database migration is required.
- Callers of `create_list` / `POST /recording_studio_api/api/v1/lists` can omit `parent_id` to create under the connected workspace.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0181).

## [0.18.0] - 2026-12-08

### Changed

* MCP mode for `recording_studio_add_to_list` matches the web menu on mcp_ui 0.13.0. An editable row calls `add_to_list`, and calls `remove_from_list` when that row is already pressed. `create_list` sends `parent_id` from `$record.root_id` and keeps the open record. The menu reloads after add, remove, and create. The heart is pressed when any row is pressed, and shows the solid icon instead of the outline. A view-only row still has no call. Web mode is unchanged.
* Development and dummy Gemfiles pin `recording_studio_mcp_ui` `v0.13.0`. The gemspec does not depend on it, and the apps do not load the engine.

### Upgrade notes

- Pin `v0.18.0`. No database migration is required.
- MCP mode needs mcp_ui `0.13.0`. Web callers of `recording_studio_add_to_list` stay the same.
- The host widget must register `remove_from_list` along with `list_lists`, `add_to_list`, and `create_list`.
- In MCP mode the heart uses the outline and solid forms of `icon:`. `icon_variant:` no longer picks a single heart. Web mode still uses `icon_variant:`.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0180).

## [0.17.0] - 2026-12-08

### Added

* `recording_studio_add_to_list(mode: :mcp)` renders the same add-to-list menu with no recording. On open it calls `list_lists` with `recording_id` from `$record.id`. A row calls `add_to_list` and sets pressed from `contains`. The name field calls `create_list`. Web mode is unchanged. Pass `rows:` to preview membership.
* Development and dummy Gemfiles pin `recording_studio_mcp_ui` `v0.12.0`. The gemspec does not depend on it, and the apps do not load the engine.

### Upgrade notes

- Pin `v0.17.0`. No database migration is required.
- Web callers of `recording_studio_add_to_list` stay the same. `mode:` defaults to `:web`.
- MCP mode needs mcp_ui `0.12.0`. Attribute names live in `RecordingStudioLists::AddToListMcp::Attributes`. The host widget must register `list_lists`, `add_to_list`, and `create_list`.
- A row does not call `remove_from_list`. `create_list` sends the name only, and that result can replace the open record. The menu does not reload after create. The filled heart ships in mcp_ui 0.13.0. Re-pin then. This release does not swap the heart icon.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0170).

## [0.16.0] - 2026-12-08

### Added

* `list_lists` accepts an optional `recording_id`. Each list row then includes `contains`: true when that list already has the record, false when it does not, and null when the caller can view the list but cannot change it. Leave `recording_id` out and the response stays the same.
* `RecordingStudio::Lists.member_list_ids` is the membership lookup shared by the add-to-list menu and `list_lists`.

### Changed

* Development and dummy Gemfiles pin `recording_studio_api` `v1.27.0` (`~> 1.27`). The gemspec does not depend on it. The dummy public API `root_type` is `Workspace`. Operations is a separate API, so a workspace key cannot call it.

### Upgrade notes

- Pin `v0.16.0`. No database migration is required.
- Hosts that publish list OpenAPI need `recording_studio_api` `>= 1.27.0` and `< 2`. That release keeps a declared 200 schema, so `list_items` and `list_addable` document `records` only. `contains` is on the `list_lists` record schema.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0160).

## [0.15.3] - 2026-12-08

### Added

* OpenAPI response schemas for the membership actions `list_add`, `list_remove`, `list_items`, and `list_addable`. `list_add` and `list_remove` document the list they return. `list_items` and `list_addable` document `records` of `id` and `type`. Each schema includes an example. Response bodies are unchanged. `list_addable` stays on the operations API.

### Security

* Development and dummy lockfiles pin `websocket-driver` 0.9.2. That covers CVE-2026-144293 and CVE-2026-144294 in 0.9.1. The gemspec does not depend on `websocket-driver`. Hosts that bundle Rails resolve it themselves.

### Upgrade notes

- Pin `v0.15.3`. No upgrade steps are required. No database migration is required.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0153).

## [0.15.2] - 2026-12-07

### Fixed

* `RecordingStudio::Lists.items` preloads each target recording's recordable in one query per recordable type. A list page no longer loads that recordable once per item.

### Upgrade notes

- Pin `v0.15.2`. No database migration is required.
- `Lists.items` still returns the same target recordings. Callers do not change.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0152).

## [0.15.1] - 2026-12-04

### Fixed

* `list_lists` (index) no longer requires `parent_id`. When it is omitted, the parent is the connected workspace from `context.root_recording`, still resolved through `context.scoped_recordings`. Passing `parent_id` is unchanged. `create_list` still requires `parent_id`.

### Upgrade notes

- Pin `v0.15.1`. No database migration is required.
- Public callers of `list_lists` / `GET /recording_studio_api/api/v1/lists` can omit `parent_id` to list under the connected workspace.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0151).

## [0.15.0] - 2026-11-30

### Added

* Optional Admin section `lists` when the host loads Recording Studio Admin and Recording Studio Metrics. Site admins see list totals, list item totals, compact lines for the last 4 weeks, and a List activity screen. Hosts that allowlist admin sections add `section :lists`.

### Changed

* Development and dummy apps pin Admin `v2.23.0` and Metrics `v0.11.0`.

### Upgrade notes

- Pin `v0.15.0`. No database migration is required.
- Hosts that allowlist admin sections add `section :lists`. The section stays off a root that does not list it.
- Admin and Metrics stay optional. The section registers only when both are loaded.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0150).

## [0.14.0] - 2026-11-26

### Removed

* **Breaking.** Lists is no longer registered on the API named `operations` when this gem loads. `Api.register!` skips that API. Named list CRUD tools stay on the public MCP list only. Hosts that included those names on the operations MCP server stop offering `create_list` and the other list tools there.

### Added

* Optional list metrics when the host loads `recording_studio_metrics`: `lists.total`, `lists.over_time`, `list_items.total`, and `list_items.over_time`. MCP catalog names are `lists-total`, `lists-over_time`, `list_items-total`, and `list_items-over_time`. Those catalog names are `RecordingStudioLists::McpCopy.tool_names[:operations]`. Metrics stay staff-only on the operations API. The host still calls `RecordingStudioMetrics::Api.register!(api: :operations)` to publish the catalog. Metrics and MCP stay optional.

### Changed

* Development and dummy apps pin Recording Studio `v7.8.0`, Accessible `v0.58.0`, Orderable `v0.12.0`, Moveable `v6.1.0`, Trashable `v1.3.0`, Metrics `v0.10.0`, Icons `v0.5.0`, Logs `v0.9.0`, and API `v1.20.0`. Admin stays `v2.19.1`. Flatpack stays `v0.2.0`. The dummy also pins Cache `v0.8.0` and Root Switchable `v0.17.0`. Each pin is `~> major.minor` plus the tag.

### Upgrade notes

- Pin `v0.14.0`. No database migration is required.
- Keep `tool_names[:public]` on the public MCP server. Put `tool_names[:operations]` (the four list metric catalog names) on the operations MCP server. Do not put list CRUD tools there.
- Stop calling list CRUD or `list_addable` on the operations API unless the host calls `RecordingStudioLists::Api.register_api(:operations)` on purpose.
- Hosts that load Metrics and Admin can execute `lists.total`, `lists.over_time`, `list_items.total`, and `list_items.over_time` on operations. The grant must hold `:view` on the Admin access recording. A workspace token is denied. Metrics deny when Admin is not loaded.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0140).

## [0.13.1] - 2026-11-23

### Added

* Named Recording Studio MCP tools for workspace lists when the host loads `recording_studio_mcp`: `list_lists`, `show_list`, `create_list`, `update_list`, `delete_list`, `add_to_list`, `remove_from_list`, and `list_list_members`. `list_addable` is on the operations list only. Presskits already owns `list_items`, so membership listing uses `list_list_members`.

### Changed

* Dummy app pins `puma` `8.1.2`, `net-ssh` `7.3.10`, and `brakeman` `8.1.1`. Dummy `.ruby-version` is `3.3.14`. Root `Gemfile.lock` also pins `puma` `8.1.2`.

### Upgrade notes

- Pin `v0.13.1`. No database migration is required.
- Hosts that use Recording Studio MCP `>= 0.45.2` get these named tools when this gem loads. Include `RecordingStudioLists::McpCopy.tool_names[:public]` on the public server and `[:operations]` on the operations server. MCP is still optional.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0131).

## [0.13.0] - 2026-11-18

### Changed

* Require Flatpack `>= 0.2.0`. Development and dummy apps pin `v0.2.0`.
* Add to list renders a check icon on the server for every list name. The `hidden` attribute marks a list that does not contain the recording. Choosing the name shows or hides that icon.

### Upgrade notes

- Pin `v0.13.0` and upgrade `flat_pack` to `0.2.0` at the same time.
- No database migration is required.
- Remove a manual `flat_pack/heroicons` importmap pin. Flatpack 0.2.0 removed `flat-pack--icon` and `heroicons.js`.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0130).

## [0.12.0] - 2026-11-18

### Removed

* The public API no longer registers `list_addable` (List addable records). MCP tools built from that API lose the action too. Add to list takes a recording id the caller already has.

### Changed

* The API named `operations` still registers `list_addable`.

### Upgrade notes

- Pin `v0.12.0`. No database migration is required.
- Stop calling `list_addable` on the public API. Pass a recording id you already have to Add to list.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-0120).

## [0.11.3] - 2026-11-18

### Changed

* Development and dummy apps pin Recording Studio `v7.7.2`, Flatpack `v0.1.379`, Accessible `v0.54.1`, Orderable `v0.11.1`, Admin `v2.19.0`, API `v1.17.0`, Icons `v0.4.2`, Logs `v0.8.2`, Moveable `v6.0.3`, Trashable `v1.2.3`, and Metrics `v0.9.2`. The dummy also pins Cache `v0.7.1` and Root Switchable `v0.16.1`.
* `view_component` is `~> 4.19`. Dummy `simplecov` is `~> 0.22`.
* The dummy adds `config/recording_studio_api.yml` (`shared: {}`) and API client owner columns (`owner_type`, `owner_id`). Keys issued in the dummy set `owner` to the actor. The dummy does not include the Recording Studio 7.4, 7.5, or 7.7 migrations.

### Upgrade notes

- Pin `v0.11.3`. There is no lists migration.
- Host apps MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations.
- Hosts that use Recording Studio API copy `20261117000024_add_owner_to_recording_studio_api_api_clients`, set `owner` on each API client, and add `config/recording_studio_api.yml`.
- Gemspec ranges stay Recording Studio `>= 7.0`, `< 8.0`, Accessible `>= 0.44.0`, `< 1.0`, Orderable `>= 0.10.0`, `< 1.0`, and Flatpack `>= 0.1.341`.

## [0.11.2] - 2026-11-17

### Changed

* MCP and OpenAPI titles for the membership actions are Add to list, Remove from list, List items, and List addable records. Descriptions that name those tools use the same titles. Paths stay `list_add`, `list_remove`, `list_items`, and `list_addable`. The registration tag stays Lists. Published operations stay on the List tag. Index, show, create, update, and delete keep the API summaries: List lists, Get a list, Create a list, Update a list, and Delete a list.

### Upgrade notes

- Pin `v0.11.2`. No migration is required.
- Request paths and fields did not change.
- Point clients at the titles above.

## [0.11.1] - 2026-11-17

### Changed

* List API and MCP copy now says what each tool does, when to use it, where ids come from, what comes back, and which calls cannot be undone. The Lists section intro is plain language. `recording_id`, `name`, `description`, `parent_id`, and the list `id` each have a description.
* The dummy app pins the latest GitHub releases: Recording Studio `v7.3.0`, Accessible `v0.45.1`, Trashable `v1.0.1`, Cache `v0.7.0`, API `v1.2.1`, Admin `v2.18.0`, Logs `v0.8.0`, Moveable `v6.0.0`, Icons `v0.4.0`, and Flatpack `v0.1.377`. Orderable stays `v0.10.0`, Root Switchable stays `v0.16.0`, and Metrics stays `v0.9.0`. The development Gemfile is unchanged.
* The dummy sets `config.admin_root_resolver` to the Studio Workspace root recording. Accessible 0.45 denies its mounted pages when that resolver is missing.
* The dummy schema copies core migration `20261116120000_add_recording_studio_events_timeline_index`.
* The dummy adds `RecordingStudioApi::AdminApi` to `recordable_types` only when `admin_root_recordable_type_names` is present. API 1.2 declares that recordable only in that case. This dummy sets the list to empty, so AdminApi stays unregistered.

### Upgrade notes

- Pin `v0.11.1`. No migration is required. Tool descriptions changed. Request and response fields did not.

## [0.11.0] - 2026-11-15

### Changed

* Require Recording Studio `>= 7.0`, `< 8.0`. Accessible is `>= 0.44.0`, `< 1.0`. Orderable is `>= 0.10.0`, `< 1.0`.
* Development apps pin Recording Studio `v7.0.0`, Accessible `v0.44.0`, Orderable `v0.10.0`, Trashable `v0.17.0`, Root Switchable `v0.16.0`, Admin `v2.16.0`, API `v0.23.4`, and Metrics `v0.9.0`. Cache, Icons, Logs, Moveable, and Flatpack stay on `v0.6.3`, `v0.2.1`, `v0.7.4`, `v4.1.1`, and `v0.1.356`.
* Seeds and tests that create a root call `RecordingStudio.create_root_recording!`. Lookups stay on `root_recording_for`.
* The dummy `authorize_write` callback allows a write when an actor is present. It does not set `allow_unauthorized_writes`.
* Dummy seeds and the home page read kept recordings with `Recording.kept`. Trashable `0.17.0` removed `recording_studio_trashable_kept_sql`.
* The dummy schema copies core migration `20261114090000_add_root_recording_id_to_recording_studio_events`.
* Dummy and development lockfiles update `puma` to `8.1.0`. The dummy lockfile updates `msgpack` to `1.8.7`.

### Upgrade notes

- Pin `v0.11.0`. There is no lists migration.
- Require Recording Studio `>= 7.0`, `< 8.0`, Accessible `>= 0.44.0`, `< 1.0`, and Orderable `>= 0.10.0`, `< 1.0`.
- Paths that created a root with `root_recording_for` call `create_root_recording!(recordable, actor:)`. Lookups keep `root_recording_for` and handle `nil`. This gem does not create workspace roots.
- Set `config.authorize_write`. Leave `allow_unauthorized_writes` unset. `create_root_recording!` authorizes with `root_recording` nil, so the callback has to allow that create.
- Copy core migration `20261114090000_add_root_recording_id_to_recording_studio_events` when `recording_studio_events` has no `root_recording_id`.
- Replace `recording_studio_trashable_kept_sql` with `Recording.kept` or `RecordingStudio.kept_sql` on Trashable `0.17.0`.
- Dummy and development lockfiles pin `puma` `8.1.0`. The dummy lockfile pins `msgpack` `1.8.7`.

## [0.10.3] - 2026-11-15

### Changed

* Allow recording_studio < 8.0 (core 7 phase 1).

### Upgrade notes

- Pin `v0.10.3`. The gemspec allows `recording_studio >= 6.1, < 8.0`. The lower bound stays 6.1. Development apps stay on core 6.

## [0.10.2] - 2026-11-14

### Changed

* `bundle exec rake test:all` runs the gem suite and the dummy suite under one SimpleCov result for `app/` and `lib/`, including files those suites never load. The task fails when line coverage is under 94%.
* The dummy Tailwind build also scans Flatpack when the checkout sits under `/agent` or `/agent/repos`, so card utilities such as the default card background are present in the built CSS.

### Upgrade notes

- Pin `v0.10.2`. There is no lists migration and no host code change.

## [0.10.1] - 2026-11-13

### Changed

* The gemspec opens `recording_studio_accessible` from `~> 0.24` to `>= 0.24.0, < 1.0` so Accessible v0.32.0 can resolve. Orderable stays `~> 0.4`. Recording Studio stays `~> 6.1`. FlatPack stays `>= 0.1.341`.
* Development apps pin Recording Studio `v6.7.0`, FlatPack `v0.1.356`, Accessible `v0.32.0`, Orderable `v0.7.0`, Trashable `v0.14.0`, Metrics `v0.8.0`, Cache `v0.6.3`, Admin `v2.13.0`, API `v0.23.0`, Icons `v0.2.1`, Logs `v0.7.4`, Moveable `v4.1.1`, and Root Switchable `v0.15.0`.
* The dummy host sets `allow_unauthorized_writes` so Recording Studio 6.5+ writes succeed without `authorize_write`. The dummy root switcher's default root is an Accessible `:view` root, and switch-page tests grant that access, which covers the Root Switchable 0.15 floor. The dummy schema adds Trashable 0.14 `purge_at`.

### Upgrade notes

- Pin `v0.10.1`. There is no lists migration.
- Replace an Accessible pin of `~> 0.24` with `>= 0.24.0, < 1.0` (or another range that includes 0.32) before resolving this gem with Accessible v0.32.0.
- Copy the Trashable 0.14 migration and migrate when the host uses Trashable. That adds nullable `purge_at` and `idx_rs_recordings_due_purge_at`.
- Set `config.authorize_write` or `config.allow_unauthorized_writes` before Recording Studio 6.5 writes. The Root Switchable switch page requires Accessible `:view` on the current root.

## [0.10.0] - 2026-11-12

### Added

* List index, show, create, update, and delete on Recording Studio API. The handlers call `RecordingStudio::Lists.lists`, `.find`, `.create`, `.update`, and `.delete`.
* `list_add`, `list_remove`, `list_items`, and `list_addable` API capability actions (`:edit` for add and remove, `:view` for items and addable). Membership still uses the gem's lock, same-root, and no-self guards. List item CRUD and Orderable reorder stay off this resource.
* Dummy mounts Recording Studio API so hosts and MCP adapters can use the same Accessible-gated surface.

### Changed

* List index uses `AccessibleLists.for` (`:view`), the same per-list Accessible filter as the HTML index.
* Membership actions register as member actions with Lists-owned capability `:list_membership`, enabled only on `RecordingStudio::Lists::List`. Recording Studio API v0.21.3 requires a capability name for member scope and checks `applicable_to?` against that capability. A blank capability cannot be registered for member actions. The list type lists the actions with `auto_capability_actions: false`. List does not enable `:lists`. Other orderable types do not get `list_add`, `list_remove`, `list_items`, or `list_addable`.
* `RecordingStudio::Lists::List` does not enable `:lists`. Lists do not nest inside lists. Parent types still enable `:lists` to allow lists as children.

### Upgrade notes

- Pin `v0.10.0`. There is no lists migration. Hosts that already have Recording Studio API get lists when this gem loads. Install and mount API (and MCP, if you use it) as those gems document.
- Grant Accessible `:view` to list or show a list, `:edit` on the parent to create, and `:edit` on the list to update, delete, add, or remove. A list in another workspace is 404. Membership paths are `/actions/list_add`, `/actions/list_remove`, `/actions/list_items`, and `/actions/list_addable`.
- Do not enable `:lists` on `RecordingStudio::Lists::List`. Create with a list parent raises `ParentNotAllowed` (API 422).
- Development apps pin Recording Studio API `v0.21.3`, Admin `v2.11.0`, Logs `v0.7.3`, Moveable `v4.1.0`, and Icons `v0.2.0`.

## [0.9.6] - 2026-11-04

### Security

* List screens now enforce Recording Studio Accessible access on the list recording. This is a behavior change. Show needs `:view`. New, create, edit, update, destroy, add, and remove need `:edit` (`:edit` on the current root for new/create). A signed-in actor who can select the current root but has no grant gets the existing missing-list denial (404 or the "That list is missing." redirect), not a 500. Index and the add-to-list menu filter with `RecordingStudioAccessible.recording_ids_for`. Grant on the root still covers lists through Accessible inheritance. Create with no current root still redirects with the choose-place alert (`ListAccess` `rescue_from` `ParentNotAllowed`).
* `rescue_from` `InvalidList` is controller-wide, so a missing list on index (and every other action) returns 404.

### Changed

* The gemspec requires `recording_studio_accessible ~> 0.24` and `recording_studio_orderable ~> 0.4`. Development apps pin Accessible `v0.24.0` and Orderable `v0.4.8` so Recording Studio 6 resolves without a Bundler shim.
* Dummy copies Accessible 0.24 access-request migrations. Tests that need a grant call `bootstrap_owner_access!` or `grant_access` themselves.

### Upgrade notes

- This is a behavior change. Hosts must grant Accessible access on the list recording or an ancestor (usually the root). Without `:view`, show and index hide the list. Without `:edit` on the root, new and create are denied. Without `:edit` on the list, the edit form, updates, deletes, and membership changes are denied as a missing list. Denied screens use 404 or the missing-list redirect on purpose, not Accessible's 403.
- Add `recording_studio_accessible ~> 0.24` if the host does not already bundle it. Copy Accessible migrations if they are not already installed. No lists migration is required.
- List screens authorize through Accessible `ControllerAuth#authorize_recording!`. Ruby `RecordingStudio::Lists` helpers still do not check access. Pin Orderable to a tag that allows Recording Studio 6 (`v0.4.8`).

## [0.9.5] - 2026-11-03

### Changed

* Index and show lists pass FlatPack List `spacing: :none` instead of `class: "!space-y-0"`. The old pin applied `flex` `gap-3` that `!space-y-0` never removed, so rows no longer get that default gap and sit tighter. FlatPack emits no gap class for `:none` (first tagged in v0.1.341).
* Development apps pin Flatpack `v0.1.341`. The gemspec requires `flat_pack >= 0.1.341`.
* Root and dummy lockfiles update `nokogiri` to `1.19.7` and `rails-html-sanitizer` to `>= 1.7.2` for Bundler Audit.

### Upgrade notes

- No migration is required.
- Hosts that copied the list templates should pass `spacing: :none` on `FlatPack::List::Component` and drop the `!space-y-0` class. Need Flatpack `>= 0.1.341` (List `spacing: :none` first tagged in v0.1.341). Pin the development tag `v0.1.341`.
- Root and dummy lockfiles pin `nokogiri` `1.19.7` and `rails-html-sanitizer` `>= 1.7.2`.

## [0.9.4] - 2026-11-02

### Changed

* List index, new, edit, and show wrap their page body in `FlatPack::Stack` (`gap: :lg`) instead of a `flex w-full flex-col gap-6` div. Spacing stays 1.5rem.
* List rows on index and show use List `align: :center` instead of `class: "!items-center"`.

### Upgrade notes

- No migration is required.
- Hosts that copied the list templates should render `FlatPack::Stack::Component.new(gap: :lg)` and pass `align: :center` on `FlatPack::List::Component`.

## [0.9.3] - 2026-10-30

### Changed

* The add-to-list menu uses Flatpack 0.1.331 Dropdown host hooks. The check sits on the trailing edge with `icon_position: :end`. The name field lives in `menu_form`, so the panel is a dialog and stays open while you type. List names stay open after a click (`keep_open: true`). Rows are `type: "button"` so a teleported menu does not POST the page. The menu is `min-w-[18rem]`. Clicks bind on the menu node, which Flatpack moves to `document.body`.
* The add-to-list panel is now `role=dialog` instead of `role=menu` (accessibility change from the FlatPack kit).
* Development apps pin Flatpack `v0.1.331`. The gemspec requires `flat_pack >= 0.1.331`.

### Upgrade notes

- No migration is required.
- Hosts that render `recording_studio_add_to_list` need Flatpack `>= 0.1.331`. Pin the development tag `v0.1.331`.
- If you replaced `_add_to_list.html.erb`, drop `[&>svg]:order-last`, stop moving the create form into `[role=menu]`, and use `icon_position: :end`, `keep_open: true`, `menu_class:`, `menu_attributes:`, and `menu_form` instead.
- Rebuild host Tailwind so `min-w-[18rem]` and `ms-auto` exist if the host did not already use them. Reload kit JavaScript.

## [0.9.2] - 2026-10-28

### Changed

* Stop tracking SimpleCov output under `coverage/` and `test/dummy/coverage/`; both directories are gitignored.
* Docs match the current pins and install generator: development Flatpack tag `v0.1.329`, no `flat_pack` gemspec dependency, default engine mount `/recording_studio_lists`.

### Upgrade notes

- No migration is required.
- No host code change is required. Ignore SimpleCov HTML under `coverage/` if it was checked out from an older tree.

## [0.9.1] - 2026-10-28

### Changed

* Development apps pin Flatpack `v0.1.329`. The dummy app no longer prepends PageNav or Card shims. Native PageNav is `with_link`, `with_back`, `with_close`, `with_action`, and `with_item`. Card takes `background`, `border`, `shadow`, `hover`, `padding`, `inset`, and `radius`, not `style:`. List screens already used `flat_pack_page_nav(back_href:, back_tooltip:)` and `border: :default` on filled cards.
* Dummy/dev sibling pins align with the resolving set: Root Switchable `v0.10.0`, Cache `v0.5.1`, Accessible `v0.21.0`, Metrics `v0.6.1`, Trashable `v0.11.3` (`require: false`). Recording Studio stays `v6.1.0`.
* Dummy lockfile updates `net-ssh` `7.3.0` → `7.3.8` (advisory floor `>= 7.3.5`).

### Upgrade notes

- No migration is required.
- Dummy and development Gemfiles pin Flatpack tag `v0.1.329`. Delete dummy PageNav and Card prepends that mapped `anchor_url` / `anchor_label` and dropped `style:`. Hosts that still compile against Flatpack `0.1.315` can keep that pin; this gem still has no `flat_pack` gemspec dependency.

## [0.9.0] - 2026-10-26

### Added

* `RecordingStudio::Lists.update` revises a list name and description. The recording id stays, a new list snapshot is stored, and Recording Studio records an `updated` event. A blank name raises `BlankName`. A missing list or another recordable raises `InvalidList`.
* The lists index Actions menu includes Edit list. The edit screen patches the list.

### Changed

* List screens use the Recording Studio 6.1 default layout. The title and subtitle come from `content_for`. Back uses `flat_pack_page_nav`. The new-list button sits in the page body under the title. It is not registered in the page nav.
* Delete list is an Actions menu on each index row. The menu item says Delete list, uses the trash icon, and posts `method: :delete`. The list page does not show a delete control. A member name is a link when the host can route the recordable or the recording, and plain text otherwise.
* An empty list show page uses `FlatPack::EmptyState`. The item card sits in the two-column grid only when the list has items.
* A filled list index and show pass `border: :default` on `FlatPack::Card`. Flatpack's nil border uses the theme width, and the rounded theme sets that width to 0.
* The dummy Tailwind build scans installed `flatpack-<rev>` and `RecordingStudio-<rev>` checkouts (`app/components`, `app/helpers`, and Recording Studio `app/views`) under `vendor/bundle`, `/usr/local/bundle`, and the system gem home.
* `RecordingStudioLists.configuration.layout` accepts `nil`, `false`, a layout name, or a callable with the keyword `controller:`. `nil` uses `RecordingStudio.configuration.layout`, then `"recording_studio/default_layout"`.
* Require Recording Studio `~> 6.1`. The development apps pin tag `v6.1.0`, Flatpack `v0.1.315`, and `view_component` `4.19.0`. Minitest stays below 6 so the suite keeps `stub`.
* Development Ruby pin is `3.3.13`. The gem still requires Ruby `>= 3.3.0`. GitHub `ubuntu-latest` only installs the latest 3.3 patch.

### Removed

* `RecordingStudio::UsesDefaultLayout` on the lists controller. Recording Studio 5.0 removed that module.
* Inline `FlatPack::PageTitle` on the list index, show, and new screens, so the layout renders the only `h1`.

### Upgrade notes

- No migration is required.
- Pin Recording Studio `~> 6.1` and Flatpack `>= 0.1.315`.
- Set `RecordingStudioLists.configuration.layout` when list screens should not use the core layout. See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-090).
- Delete list is the Actions menu on the lists index. Edit list is the item above it. The list page no longer shows a delete control in the top-right.
- The new-list button is in the page body, under the title. It is no longer registered with `register_page_nav`.
- Filled list cards use `border: :default`. Rebuild Tailwind so the Flatpack card border, background, padding, and radius utilities are in the host CSS.
- Published Orderable, Accessible, Trashable, Root Switchable, Metrics, and Cache tags still require Recording Studio below 5. An app that uses those tags cannot resolve this gem until those addons allow 6.1.0.

## [0.8.0] - 2026-10-20

### Added

* `recording_studio_add_to_list` accepts `icon_only:` and `round:` and passes
  them to `FlatPack::Button::Dropdown`. Both default to `false`.
* Shipped English `recording_studio.lists.add_to_list.icon_only` ("Add to list")
  is the accessible name when an icon-only trigger's `text:` is blank.

### Changed

* `show_chevron` no longer defaults to `true`. When you omit it, Dropdown shows
  the chevron on a labeled trigger and hides it on an icon-only trigger.
  `icon_only: true` with `show_chevron: true` raises `ArgumentError`.
* Development app pins Flatpack `v0.1.276` and Recording Studio `v4.7.1`.
  Recording Studio 4.7.1 builds page nav with `with_back`, `with_close`, and
  `with_item`. Flatpack 0.1.274 removed the old PageNav keywords.

### Upgrade notes

- No migration is required. A labeled trigger renders the same markup.
- Hosts that pass `icon_only:` or `round:` need Flatpack >= 0.1.276.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-080).

## [0.7.0] - 2026-10-14

### Added

* English fallback for shipped `recording_studio.lists.*` keys when the active
  locale has no translation: call sites use `RecordingStudio.t` /
  `RecordingStudioLists::Copy.t`, and the engine registers
  `config/locales/en.yml` via
  `RecordingStudio::Translation.register_shipped_english` at boot (before
  `recording_studio.load_shipped_english`). Fallback comes from the loaded
  English, host overrides included, then the caller's `default:`, then the
  merged gem-shipped table.
* Require Recording Studio `~> 4.7` (root and dummy GitHub pin `v4.7.0`)

### Changed

* View, helper, and controller copy lookups drop hand-copied English
  `default:` values that matched `en.yml`; English still comes from the gem
  locale file / loaded `:en` backend
* `RecordingStudioLists::Copy.t` routes through `RecordingStudio.t`

### Upgrade notes

- No migration or host code change is required for English.
- Pin Recording Studio `~> 4.7`. Addon engines that ship
  `recording_studio.lists.*` English rely on
  `RecordingStudio::Translation.register_shipped_english` so keys remain
  available after the loaded `:en` backend is pruned.
- Fallback comes from the loaded English, host overrides included.
- Only this gem's `recording_studio.lists.*` keys use `RecordingStudio.t`;
  host or other-namespace keys stay on `I18n.t` with main's `default:`.
- A plain `default:` with no interpolation is returned as a plain
  (non-html_safe) String, so views will escape it. Interpolating caller
  `default:` on a missing `_html` key is stricter than main/view `t` (args
  escaped, result html_safe).
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-070).

## [0.6.0] - 2026-10-14

### Changed

* List item order now uses Recording Studio Orderable. `RecordingStudio::Lists::List`
  opts into `RecordingStudio::Capabilities::Orderable.to(allows: ["RecordingStudio::Lists::ListItem"])`.
  Membership order is stored on `recording_studio_recordings.recording_studio_orderable_position`
  instead of a lists-owned `position` column on `recording_studio_list_items`.
* `RecordingStudio::Lists.items` reads through `recording_studio_orderable_children`.
  `RecordingStudio::Lists.add` writes `max + 1` onto Orderable storage only — it does
  not call `recording_studio_orderable_append!` / reorder, so it does not renumber
  siblings, log a `reordered` event, or run Orderable's reorder access check (same
  as main's membership add).
* Gemspec depends on `recording_studio_orderable`, `~> 0.3`. Root and dummy Gemfiles
  pin GitHub tag `v0.3.1`.

### Removed

* `recording_studio_list_items.position` and check constraint
  `recording_studio_list_items_position_check` (migrated away for existing hosts;
  omitted from the create migration for new installs).

### Upgrade notes

- Add `recording_studio_orderable` (GitHub tag `v0.3.1` or compatible `~> 0.3`).
- Run `bin/rails generate recording_studio_orderable:migrations` and migrate so
  `recording_studio_orderable_position` exists before the lists data migration.
- Run `bin/rails generate recording_studio_lists:migrations` then `bin/rails db:migrate`.
  The data migration backfills each list-item recording with a per-parent
  `ROW_NUMBER()` ordered by `COALESCE(position, 0), recording id` (main's read
  order, including ties and nulls), then drops the lists-owned column and check
  constraint. `down` restores the column and renumbers each list to contiguous
  1-based positions from the current Orderable order.
- Public `RecordingStudio::Lists` call sites are unchanged. Hosts that call
  `recordable.position` on list items must switch to Orderable
  (`recording.recording_studio_orderable_position` or
  `list.recording_studio_orderable_children`).
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-060).

## [0.5.0] - 2026-10-12

### Added

* English Rails I18n keys for controller flashes, error messages, JS client
  strings, and recordable label catalog keys under `recording_studio.lists`
  (`flashes.*`, `errors.*`, `js.*`, `recordables.*`)
* Always-loaded dummy host override
  `test/dummy/config/locales/recording_studio_lists_host.en.yml` on the rarely
  shown `index.home` key (lists page-nav back label)
* Locale regression: every `lib/**/*.rb` file must not mention
  `i18n.load_path` / `I18n.load_path`
* Record Recording Studio GitHub pin `v4.4.0` (root and dummy Gemfiles; the
  unreleased pin bullet was dropped when 0.4.0 shipped)
* Record Recording Studio GitHub pin `v4.5.0` (root and dummy Gemfiles; core
  i18n wave 2)

### Changed

* Controller flash/notice/alert copy resolves through
  `RecordingStudioLists::Copy.t(..., default: <main English>)` at the render
  site (English output unchanged)
* List error alerts / JSON / blank-name form errors translate at the controller
  render site by exception class (`default: error.message`); the missing-root
  path still raises `ParentNotAllowed` with main's literal
  `"Choose a place for this list first."` and swaps that literal at the flash
  site
* Public error classes keep main's literal English default messages (no new
  exception types; no unused `MESSAGE` constants)
* Add-to-list helper keeps main's `text: I18n.t("recording_studio.lists.add_to_list.trigger")`
  and adds English `default: "Add to list"`
* Add-to-list Stimulus client errors read `data-blank-name` /
  `data-save-failed` from the create form, with English fallbacks in JS
* View `t(...)` calls pass English `default:` values

### Upgrade notes

- No migration or host code change is required for English.
- To translate or override the new defaults, add keys under
  `recording_studio.lists.flashes`, `errors`, `js`, and `recordables` in the
  host's locale files.
- Public model / helper defaults stay English. Translate at your render call
  sites (or rely on the gem's controller / partial sites).
- `recording_studio_add_to_list` still defaults `text:` to `"Add to list"`.
  Pass your own `text: t(...)` when the host label should follow the locale.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-050).

## [0.4.0] - 2026-10-09

### Added

* English Rails I18n keys for static interface copy in the gem's own lists
  screens and add-to-list helper (`config/locales/en.yml` under
  `recording_studio.lists`)

### Changed

* Index, new, show, and add-to-list view copy resolve through `t(...)`
  (English output unchanged)

### Upgrade notes

- No migration or host code change is required for English.
- To translate or override the defaults, add keys under
  `recording_studio.lists` in the host's locale files.
- See [MIGRATION_NOTES.md](MIGRATION_NOTES.md#upgrading-to-040).

## [0.3.0] - 2026-09-29

### Added
- List and list item recordables. Membership is a child recording that points at an existing recording.
- `RecordingStudio::Lists` for create, add, remove, items, lists, find, addable, and delete.
- Index, new, and show screens mounted with the engine.
- `recording_studio_add_to_list` renders a menu of list names. A check sits to the right of lists that already hold the recording, so the name stays put. Choosing a name adds or removes it and the check follows. `icon:` takes any heroicon, `text: ""` leaves the label off, and `show_chevron: false` hides the arrow. List opens a name field in the menu. Saving creates the list and adds the recording there.

### Upgrade notes
- Register `RecordingStudio::Lists::List` and `RecordingStudio::Lists::ListItem`.
- Enable `:lists` on the host root type.
- Run `bin/rails generate recording_studio_lists:migrations`, then `bin/rails db:migrate`.
- Mount `RecordingStudioLists::Engine` after the host routes.

## 0.2.2 - 2026-09-11

### Changed
- Gemspec `recording_studio` floor `~> 4.1` → `~> 4.2` so copied addons match Accessible 0.7+.
- Dummy Accessible tag `v0.6.0` → `v0.9.1`; FlatPack tag `v0.1.133` → `v0.1.177`. Recording Studio stays `v4.2.0`; Root Switchable stays `v0.5.0`.
- Root `Gemfile.lock` Rails `8.1.1` → `8.1.3.1` (with `json` `2.21.2`, `mail` `2.9.1`, `nokogiri` `1.19.4`) to match the dummy host lock and Active Storage CVE-2026-66066.
- Extra Cloud Agent skills now come from the plugin catalog (`skill-sources.json`) instead of a hardcoded extra URL. A missing or invalid catalog is skipped so Recording Studio skills still fetch. Failures still warn and exit 0.
- Docs and pin tests no longer mention `recording_studio/v3.0.0`, FlatPack `v0.1.133`, or Accessible `v0.6.0`.

### Added
- After skills, the Cloud Agent fetch hook lists plugin `*.mdc` rules from `RecordingStudio_cursor_plugin` into `.cursor/rules/` (gitignored, not packaged). A missing rules directory warns and skips. Failures still exit 0.
- Cloud Agent skill-fetch hook so copied addons load Recording Studio skills at Build time. `.cursor/environment.json` names the environment `recording-studio-gem-template`. `install` is `.cursor/install.sh`, which runs `.cursor/fetch-skills.sh` after provisioning. `snapshot` is omitted on purpose so Builds run install instead of reusing a laptop Personal snapshot. The script lists `recording-studio-*` skill ids from the public GitHub contents API and writes each `SKILL.md` into `.cursor/skills/` (gitignored, not packaged). Failures warn and still exit 0.
- Dummy Accessible migration for `depends_on_recording_id` (Accessible 0.8+).

### Upgrade notes
- Bump addon gemspecs to `spec.add_dependency "recording_studio", "~> 4.2"`.
- Point host/dummy Gemfiles at Accessible `v0.9.1` and FlatPack `v0.1.177` (Recording Studio tag stays `v4.2.0`).
- Run `bin/rails generate recording_studio_accessible:migrations` then `bin/rails db:migrate`. Do not hand-edit Accessible tables.
- Rebuild Tailwind after the FlatPack tag bump: `bin/rails tailwindcss:build`.
- Align root gem-suite `Gemfile.lock` Rails to `8.1.3.1` if it is still on `8.1.1`.

## 0.2.1 - 2026-09-01

### Added
- Full Cloud Agent development environment. `.cursor/install.sh` now provisions the whole stack at Build time on Cursor's default image — Ruby (pinned by `.ruby-version`), PostgreSQL 16, gem dependencies for both the gem and the dummy host app, the seeded dummy database, and compiled Tailwind/FlatPack CSS — then runs the existing `.cursor/fetch-skills.sh`. `snapshot` stays omitted so Builds run `install` as before.
- `.cursor/start.sh` per-boot hook that starts PostgreSQL and waits for readiness.
- `.cursor/environment.json` now declares `start` plus `rails-server` and `tailwind-watch` terminals and exposes port 3000, so a fresh Cloud Agent boots straight into a running, signed-in-ready dummy app.

### Notes
- The install script is idempotent; running it against a warm machine reuses the existing Ruby, packages, and gems.
- No gem runtime code changed. `.cursor/` files are excluded from the packaged gem.

## 0.2.0 - 2026-08-21

New addons copied from this template are born on Recording Studio 4.x.

### Added
- Gemspec dependency `recording_studio`, `~> 4.1`
- Dummy host wiring for Accessible (`enable_capability(:accessible, on: Workspace)`) and an opt-in `RecordingStudio::Capabilities::Example.to` mixin. `.to` wraps core 4.2.0 `include_for` (not a fourth verb, and not a raw `enable_capability` / `set_capability_options` path). Installing the gem does not enable the mixin globally; only dummy Workspace opts in.
- `bin/rename_gem` leftover-identity rewrite/verification for README, homepage, and changelog URLs that still say `RecordingStudioLists` or point at `bowerbird-app/recording_studio_lists`

### Changed
- Dummy GitHub tags: Recording Studio `v4.2.0`, Accessible `v0.6.0`, Root Switchable `v0.5.0`, FlatPack `v0.1.133`
- Dummy authenticated layout is Recording Studio's default layout plus FlatPack CSS/JS; Devise keeps its own sign-in layout
- Dummy app security pins: Rails `8.1.3.1`, `json` `2.21.2`, `mail` `2.9.1`, Brakeman `8.0.6`
- Require `RecordingStudio::Hooks` and `RecordingStudio::Services::BaseService` from core instead of shipping copies

### Removed
- Copied `lib/recording_studio_lists/hooks.rb` and `lib/recording_studio_lists/services/base_service.rb`
- Product-shipped `ExampleService`
- Custom `flat_pack_sidebar` authenticated shell

### Upgrade notes
- Point dummy or host Gemfiles at Recording Studio `v4.2.0` (not `recording_studio/v3.0.0`)
- Add `spec.add_dependency "recording_studio", "~> 4.1"` to addon gemspecs
- Include `RecordingStudio::UsesDefaultLayout` (or set `layout "recording_studio/default_layout"`) for authenticated screens
- Delete any copied Hooks or BaseService files and require the core classes
- Keep recordable declarations; they are required, not a v3-only concern
- If Accessible is bundled, call `RecordingStudio.enable_capability(:accessible, on: Workspace)` (or your root type)

## 0.1.2 - 2026-07-21

### Changed
- Bumped the dummy app FlatPack dependency from `v0.1.33` to `v0.1.129`

## 0.1.1 - 2026-04-28

### Changed
- Bumped the dummy app FlatPack dependency from `0.1.2` to `0.1.33` and pinned it by tag in `test/dummy/Gemfile`

## 0.1.0 - 2025-12-04

### Added
- Initial release
- Rails mountable engine structure
- PostgreSQL with UUID primary keys support
- TailwindCSS v4 integration
- GitHub Codespaces devcontainer configuration
- Docker Compose setup with PostgreSQL and Redis
- Install generator for host applications
- Comprehensive README and documentation
- Basic test suite with Minitest

[Unreleased]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.26.0...HEAD
[0.26.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.25.1...v0.26.0
[0.25.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.25.0...v0.25.1
[0.25.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.24.1...v0.25.0
[0.24.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.24.0...v0.24.1
[0.24.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.23.0...v0.24.0
[0.23.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.22.0...v0.23.0
[0.22.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.21.2...v0.22.0
[0.21.2]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.21.1...v0.21.2
[0.21.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.21.0...v0.21.1
[0.21.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.20.4...v0.21.0
[0.20.4]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.20.3...v0.20.4
[0.20.3]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.20.2...v0.20.3
[0.20.2]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.20.1...v0.20.2
[0.20.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.20.0...v0.20.1
[0.20.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.19.1...v0.20.0
[0.19.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.19.0...v0.19.1
[0.19.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.18.2...v0.19.0
[0.18.2]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.18.1...v0.18.2
[0.18.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.18.0...v0.18.1
[0.18.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.17.0...v0.18.0
[0.17.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.16.0...v0.17.0
[0.16.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.15.3...v0.16.0
[0.15.3]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.15.2...v0.15.3
[0.15.2]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.15.1...v0.15.2
[0.15.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.15.0...v0.15.1
[0.15.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.14.0...v0.15.0
[0.14.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.13.1...v0.14.0
[0.13.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.13.0...v0.13.1
[0.13.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.12.0...v0.13.0
[0.12.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.11.3...v0.12.0
[0.11.3]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.11.2...v0.11.3
[0.11.2]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.11.1...v0.11.2
[0.11.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.11.0...v0.11.1
[0.11.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.10.3...v0.11.0
[0.10.3]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.10.2...v0.10.3
[0.10.2]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.10.1...v0.10.2
[0.10.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.10.0...v0.10.1
[0.10.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.9.6...v0.10.0
[0.9.6]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.9.5...v0.9.6
[0.9.5]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.9.4...v0.9.5
[0.9.4]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.9.3...v0.9.4
[0.9.3]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.9.2...v0.9.3
[0.9.2]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.9.1...v0.9.2
[0.9.1]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.9.0...v0.9.1
[0.9.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/bowerbird-app/RecordingStudio_lists/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/bowerbird-app/RecordingStudio_lists/releases/tag/v0.3.0
